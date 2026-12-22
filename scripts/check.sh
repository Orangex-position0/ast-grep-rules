#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo_dir"
ast-grep --version

# 只检查仓库约定的元信息格式，不尝试用文本工具解析任意 YAML。
metadata_files=()
for metadata_dir in rules rule-tests; do
  [[ -d "$metadata_dir" ]] || { echo "目录不存在：$metadata_dir" >&2; exit 1; }
  while IFS= read -r -d '' metadata_file; do
    metadata_files+=("$metadata_file")
  done < <(find "$metadata_dir" -type d -name __snapshots__ -prune -o -type f \( -name '*.yml' -o -name '*.yaml' \) -print0)
done
[[ ${#metadata_files[@]} -gt 0 ]] || { echo '没有找到规则或测试文件。' >&2; exit 1; }
awk '
  function fail(message) {
    print "元信息检查失败：" message > "/dev/stderr"
    errors++
  }
  FNR == 1 {
    paths[FILENAME] = 1
    section = ""
  }
  /^---[[:space:]]*$/ { documents[FILENAME]++ }
  /^id:/ {
    if ($0 !~ /^id: [a-z][a-z0-9-]*[[:space:]]*$/) {
      fail(FILENAME ": id 必须是未加引号的小写字母、数字和连字符")
    }
    id = $0
    sub(/^id: /, "", id)
    sub(/[[:space:]]*$/, "", id)
    ids[FILENAME] = id
    idCounts[FILENAME]++
  }
  /^[^[:space:]#]/ { section = "" }
  /^(valid|invalid):/ {
    if ($0 !~ /^(valid|invalid):[[:space:]]*(#.*)?$/) {
      fail(FILENAME ": valid 和 invalid 必须使用块列表")
    }
    section = $0
    sub(/:.*/, "", section)
    sections[FILENAME, section]++
    next
  }
  /^  -[[:space:]]/ {
    if (section == "valid" || section == "invalid") cases[FILENAME, section]++
  }
  END {
    for (path in paths) {
      if (idCounts[path] != 1) fail(path ": 必须恰有一个顶层 id")
      if (documents[path] > 1) fail(path ": 每个文件只允许一个 YAML 文档")
      id = ids[path]
      if (path ~ /^rules\//) {
        ruleCount++
        if (id in rules) fail("规则 ID 重复：" id "（" rules[id] "、" path "）")
        rules[id] = path
      } else {
        if (id in tests) fail("测试 ID 重复：" id "（" tests[id] "、" path "）")
        tests[id] = path
        if (sections[path, "valid"] != 1 || cases[path, "valid"] < 1)
          fail(path ": 必须有一个 valid 块列表，且至少一个两格缩进的列表项")
        if (sections[path, "invalid"] != 1 || cases[path, "invalid"] < 1)
          fail(path ": 必须有一个 invalid 块列表，且至少一个两格缩进的列表项")
      }
    }
    if (ruleCount < 1) fail("至少需要一条规则")
    for (id in rules) if (!(id in tests)) fail(rules[id] ": 缺少对应测试，ID=" id)
    for (id in tests) if (!(id in rules)) fail(tests[id] ": 对应规则不存在，ID=" id)
    if (errors) exit 1
    print "规则 ID、测试对应关系及正反例完整性检查通过。"
  }
' "${metadata_files[@]}"
ast-grep test

# 在独立业务项目中验证配置路径、规则选择、抑制和退出码。
trial_dir=$(mktemp -d)
trap 'rm -rf "$trial_dir"' EXIT
mkdir -p "$trial_dir/vendor/ast-grep-rules" "$trial_dir/src" "$trial_dir/probe-rules"
cp -R rules "$trial_dir/vendor/ast-grep-rules/"
cat > "$trial_dir/sgconfig.yml" <<'YAML'
ruleDirs:
  - vendor/ast-grep-rules/rules
YAML
cat > "$trial_dir/src/Sample.java" <<'JAVA'
class Sample {
  void f() {
    try { run(); }
    catch (Exception e) {}
  }
}
JAVA
cat > "$trial_dir/src/sample.rs" <<'RUST'
fn f() { let _ = tokio::sync::mpsc::unbounded_channel::<u8>(); }
RUST

check_scan() {
  local expected_status=$1 expected_id=$2 expected_count=$3
  shift 3
  local actual_status=0 actual_count total_count
  ast-grep scan --json=compact "$@" > "$trial_dir/result.json" 2> "$trial_dir/stderr" || actual_status=$?
  if [[ "$actual_status" != "$expected_status" ]]; then
    cat "$trial_dir/result.json" "$trial_dir/stderr"
    echo "扫描退出码错误：期望 ${expected_status}，实际 ${actual_status}" >&2
    exit 1
  fi
  actual_count=$(grep -oF "\"ruleId\":\"$expected_id\"" "$trial_dir/result.json" | wc -l | tr -d ' ') || true
  total_count=$(grep -oF '"ruleId":' "$trial_dir/result.json" | wc -l | tr -d ' ') || true
  if [[ "$actual_count" != "$expected_count" || "$total_count" != "$expected_count" ]]; then
    cat "$trial_dir/result.json" "$trial_dir/stderr"
    echo "规则 ${expected_id} 命中数错误：期望 ${expected_count}，实际 ${actual_count}" >&2
    exit 1
  fi
}

cd "$trial_dir"
check_scan 1 java-no-empty-catch 1 --filter '^java-no-empty-catch$' src
check_scan 0 rust-no-tokio-unbounded-channel 1 --filter '^rust-no-tokio-unbounded-channel$' src
# 完整 ID 不允许前缀匹配；选择 Rust 时不应执行 Java error。
check_scan 3 java-no-empty-catch 0 --filter '^java-no-empty$' src

cat > src/Sample.java <<'JAVA'
class Sample {
  void f() {
    try { run(); }
    // 资源可能已关闭，允许忽略重复关闭异常。
    // ast-grep-ignore: java-no-empty-catch
    catch (Exception e) {}
  }
}
JAVA
cat > src/sample.rs <<'RUST'
fn f() {
  // 发送方已有独立的配额控制。
  // ast-grep-ignore: rust-no-tokio-unbounded-channel
  let _ = tokio::sync::mpsc::unbounded_channel::<u8>();
}
RUST
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src
check_scan 0 rust-no-tokio-unbounded-channel 0 --filter '^rust-no-tokio-unbounded-channel$' src

# 临时探针使用相同匹配逻辑，验证抑制不会同时屏蔽其他规则。
sed 's/^id: java-no-empty-catch$/id: java-empty-catch-probe/' \
  vendor/ast-grep-rules/rules/java/correctness/java-no-empty-catch.yml > probe-rules/probe.yml
cat > probe-config.yml <<'YAML'
ruleDirs:
  - vendor/ast-grep-rules/rules
  - probe-rules
YAML
check_scan 1 java-empty-catch-probe 1 --config probe-config.yml --filter '^(java-no-empty-catch|java-empty-catch-probe)$' src
sed 's/^id: rust-no-tokio-unbounded-channel$/id: rust-unbounded-channel-probe/' \
  vendor/ast-grep-rules/rules/rust/rust-no-tokio-unbounded-channel.yml > probe-rules/rust-probe.yml
check_scan 0 rust-unbounded-channel-probe 1 --config probe-config.yml --filter '^(rust-no-tokio-unbounded-channel|rust-unbounded-channel-probe)$' src

# 下一行抑制不能影响后续调用或后续 catch。
cat > src/Scope.java <<'JAVA'
class Scope {
  void f() {
    try { run(); }
    // 已确认可忽略第一次调用的异常。
    // ast-grep-ignore: java-no-empty-catch
    catch (Exception e) {}
    try { run(); }
    catch (Exception e) {}
  }
}
JAVA
cat > src/scope.rs <<'RUST'
fn f() {
  // 第一个 channel 有独立的容量控制。
  // ast-grep-ignore: rust-no-tokio-unbounded-channel
  let _ = tokio::sync::mpsc::unbounded_channel::<u8>();
  let _ = tokio::sync::mpsc::unbounded_channel::<u8>();
}
RUST
check_scan 1 java-no-empty-catch 1 --filter '^java-no-empty-catch$' src/Scope.java
check_scan 0 rust-no-tokio-unbounded-channel 1 --filter '^rust-no-tokio-unbounded-channel$' src/scope.rs

# 错误的规则 ID 不能豁免检查。
sed 's/ast-grep-ignore: java-no-empty-catch/ast-grep-ignore: unrelated-rule/' src/Sample.java > src/Wrong.java
check_scan 1 java-no-empty-catch 1 --filter '^java-no-empty-catch$' src/Wrong.java
sed 's/ast-grep-ignore: rust-no-tokio-unbounded-channel/ast-grep-ignore: unrelated-rule/' src/sample.rs > src/wrong.rs
check_scan 0 rust-no-tokio-unbounded-channel 1 --filter '^rust-no-tokio-unbounded-channel$' src/wrong.rs

# 新增 warning 规则逐条验证，并保留同一行的其他规则诊断。
check_warning_rule() {
  local rule_id=$1 extension=$2 source=$3 source_file=$4
  local probe_id="${rule_id}-probe"
  local sample="src/warning-case.${extension}"
  printf '%s\n' "$source" > "$sample"
  check_scan 0 "$rule_id" 1 --filter "^${rule_id}$" "$sample"

  # 将诊断所在语句放在下一行，说明原因与抑制声明分别占一行。
  { printf '// 已复核此处的兼容性或生命周期要求。\n// ast-grep-ignore: %s\n' "$rule_id"; printf '%s\n' "$source"; } > "$sample"
  check_scan 0 "$rule_id" 0 --filter "^${rule_id}$" "$sample"
  sed "s/^id: ${rule_id}$/id: ${probe_id}/" "$source_file" > probe-rules/warning-probe.yml
  check_scan 0 "$probe_id" 1 --config probe-config.yml --filter "^(${rule_id}|${probe_id})$" "$sample"

  printf '%s\n' "$source" >> "$sample"
  check_scan 0 "$rule_id" 1 --filter "^${rule_id}$" "$sample"
  sed "s/ast-grep-ignore: ${rule_id}/ast-grep-ignore: unrelated-rule/" "$sample" > "src/wrong-warning.${extension}"
  check_scan 0 "$rule_id" 2 --filter "^${rule_id}$" "src/wrong-warning.${extension}"
}

check_warning_rule java-no-catch-throwable java \
  'class WarningCase { void f() { try { run(); } catch (Throwable e) { throw e; } } }' \
  vendor/ast-grep-rules/rules/java/correctness/java-no-catch-throwable.yml
check_warning_rule java-review-unused-local-variable java \
  'class UnusedVariableCase { void f() { int count = load(); run(); } }' \
  vendor/ast-grep-rules/rules/java/correctness/java-review-unused-local-variable.yml
check_warning_rule java-review-unbounded-executor java \
  'class WarningCase { void f() { Executors.newCachedThreadPool(); } }' \
  vendor/ast-grep-rules/rules/java/correctness/java-review-unbounded-executor.yml
check_warning_rule java-review-jackson-default-typing java \
  'class WarningCase { void f() { mapper.enableDefaultTyping(); } }' \
  vendor/ast-grep-rules/rules/java/security/java-review-jackson-default-typing.yml
check_warning_rule rust-no-blocking-sleep-in-async rs \
  'async fn warning_case() { std::thread::sleep(d); }' \
  vendor/ast-grep-rules/rules/rust/rust-no-blocking-sleep-in-async.yml
check_warning_rule rust-review-detached-spawn rs \
  'fn warning_case() { tokio::spawn(task); }' \
  vendor/ast-grep-rules/rules/rust/rust-review-detached-spawn.yml

# 真实重叠规则：抑制 Throwable warning 后，空 catch error 仍须报告，反之亦然。
cat > src/Overlap.java <<'JAVA'
class Overlap {
  void f() {
    try { run(); }
    // 最外层异常隔离，允许捕获 Throwable。
    // ast-grep-ignore: java-no-catch-throwable
    catch (Throwable e) {}
  }
}
JAVA
check_scan 1 java-no-empty-catch 1 --filter '^(java-no-catch-throwable|java-no-empty-catch)$' src/Overlap.java
sed 's/ast-grep-ignore: java-no-catch-throwable/ast-grep-ignore: java-no-empty-catch/' src/Overlap.java > src/Reverse.java
check_scan 0 java-no-catch-throwable 1 --filter '^(java-no-catch-throwable|java-no-empty-catch)$' src/Reverse.java

# 弱加密 error：覆盖业务项目来源识别、具名豁免及其他规则隔离。
cat > src/WeakCipher.java <<'JAVA'
import javax.crypto.Cipher;
class WeakCipher {
  void f() {
    Cipher.getInstance("DES");
  }
}
JAVA
check_scan 1 java-no-weak-cipher 1 --filter '^java-no-weak-cipher$' src/WeakCipher.java
sed '/    Cipher.getInstance/i\
    // 历史数据解密，兼容期保留。\
    // ast-grep-ignore: java-no-weak-cipher
' src/WeakCipher.java > src/AllowedCipher.java
check_scan 0 java-no-weak-cipher 0 --filter '^java-no-weak-cipher$' src/AllowedCipher.java
sed 's/^id: java-no-weak-cipher$/id: java-weak-cipher-probe/' \
  vendor/ast-grep-rules/rules/java/security/java-no-weak-cipher.yml > probe-rules/cipher-probe.yml
check_scan 1 java-weak-cipher-probe 1 --config probe-config.yml --filter '^(java-no-weak-cipher|java-weak-cipher-probe)$' src/AllowedCipher.java
sed 's/ast-grep-ignore: java-no-weak-cipher/ast-grep-ignore: unrelated-rule/' src/AllowedCipher.java > src/WrongCipher.java
check_scan 1 java-no-weak-cipher 1 --filter '^java-no-weak-cipher$' src/WrongCipher.java
cat > src/CipherScope.java <<'JAVA'
class CipherScope {
  void f() {
    // 历史数据解密，兼容期保留。
    // ast-grep-ignore: java-no-weak-cipher
    javax.crypto.Cipher.getInstance("DES");
    javax.crypto.Cipher.getInstance("DES");
  }
}
JAVA
check_scan 1 java-no-weak-cipher 1 --filter '^java-no-weak-cipher$' src/CipherScope.java
# 业务项目原白名单不执行新增的 error 规则。
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/WeakCipher.java

# finally return 的 error、精确选择和具名抑制范围。
cat > src/FinallyReturn.java <<'JAVA'
class FinallyReturn {
  int f() {
    try { return 1; }
    finally {
      return 2;
    }
  }
}
JAVA
check_scan 1 java-no-return-in-finally 1 --filter '^java-no-return-in-finally$' src/FinallyReturn.java
sed '/      return 2;/i\
      // 已复核覆盖返回值的兼容行为。\
      // ast-grep-ignore: java-no-return-in-finally
' src/FinallyReturn.java > src/AllowedFinally.java
check_scan 0 java-no-return-in-finally 0 --filter '^java-no-return-in-finally$' src/AllowedFinally.java
sed 's/^id: java-no-return-in-finally$/id: java-return-finally-probe/' \
  vendor/ast-grep-rules/rules/java/correctness/java-no-return-in-finally.yml > probe-rules/finally-probe.yml
check_scan 1 java-return-finally-probe 1 --config probe-config.yml --filter '^(java-no-return-in-finally|java-return-finally-probe)$' src/AllowedFinally.java
sed 's/ast-grep-ignore: java-no-return-in-finally/ast-grep-ignore: unrelated-rule/' src/AllowedFinally.java > src/WrongFinally.java
check_scan 1 java-no-return-in-finally 1 --filter '^java-no-return-in-finally$' src/WrongFinally.java
cat > src/FinallyScope.java <<'JAVA'
class FinallyScope {
  int f() {
    try { return 1; }
    finally {
      if (ready) {
        // 已复核该分支的兼容行为。
        // ast-grep-ignore: java-no-return-in-finally
        return 2;
      }
      return 3;
    }
  }
}
JAVA
check_scan 1 java-no-return-in-finally 1 --filter '^java-no-return-in-finally$' src/FinallyScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/FinallyReturn.java

# 分号空体诊断定位到控制语句，抑制声明放在控制语句之前。
cat > src/EmptyControl.java <<'JAVA'
class EmptyControl {
  void f() {
    while (read())
      ;
  }
}
JAVA
check_scan 1 java-no-empty-control-body 1 --filter '^java-no-empty-control-body$' src/EmptyControl.java
sed '/    while (read())/i\
    // 读取过程已完成所有工作，有意使用空循环。\
    // ast-grep-ignore: java-no-empty-control-body
' src/EmptyControl.java > src/AllowedControl.java
check_scan 0 java-no-empty-control-body 0 --filter '^java-no-empty-control-body$' src/AllowedControl.java
sed 's/^id: java-no-empty-control-body$/id: java-empty-control-probe/' \
  vendor/ast-grep-rules/rules/java/correctness/java-no-empty-control-body.yml > probe-rules/empty-control-probe.yml
check_scan 1 java-empty-control-probe 1 --config probe-config.yml --filter '^(java-no-empty-control-body|java-empty-control-probe)$' src/AllowedControl.java
sed 's/ast-grep-ignore: java-no-empty-control-body/ast-grep-ignore: unrelated-rule/' src/AllowedControl.java > src/WrongControl.java
check_scan 1 java-no-empty-control-body 1 --filter '^java-no-empty-control-body$' src/WrongControl.java
cat > src/ControlScope.java <<'JAVA'
class ControlScope {
  void f() {
    // 读取过程已完成所有工作，有意使用空循环。
    // ast-grep-ignore: java-no-empty-control-body
    while (read());
    if (ready);
  }
}
JAVA
check_scan 1 java-no-empty-control-body 1 --filter '^java-no-empty-control-body$' src/ControlScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/EmptyControl.java

# Spring private 事务声明：抑制位于整个方法声明（含注解）的开始行之前。
cat > src/PrivateTransaction.java <<'JAVA'
import org.springframework.transaction.annotation.Transactional;
class PrivateTransaction {
  @Transactional(readOnly=true)
  private void save() {}
}
JAVA
check_scan 1 java-no-transactional-private-method 1 --filter '^java-no-transactional-private-method$' src/PrivateTransaction.java
sed '/  @Transactional(readOnly=true)/i\
  // 已复核该声明的特殊兼容要求。\
  // ast-grep-ignore: java-no-transactional-private-method
' src/PrivateTransaction.java > src/AllowedTransaction.java
check_scan 0 java-no-transactional-private-method 0 --filter '^java-no-transactional-private-method$' src/AllowedTransaction.java
sed 's/^id: java-no-transactional-private-method$/id: java-private-transaction-probe/' \
  vendor/ast-grep-rules/rules/java/spring/java-no-transactional-private-method.yml > probe-rules/private-transaction-probe.yml
check_scan 1 java-private-transaction-probe 1 --config probe-config.yml --filter '^(java-no-transactional-private-method|java-private-transaction-probe)$' src/AllowedTransaction.java
sed 's/ast-grep-ignore: java-no-transactional-private-method/ast-grep-ignore: unrelated-rule/' src/AllowedTransaction.java > src/WrongTransaction.java
check_scan 1 java-no-transactional-private-method 1 --filter '^java-no-transactional-private-method$' src/WrongTransaction.java
cat > src/TransactionScope.java <<'JAVA'
import org.springframework.transaction.annotation.Transactional;
class TransactionScope {
  // 已复核该声明的特殊兼容要求。
  // ast-grep-ignore: java-no-transactional-private-method
  @Transactional
  private void first() {}
  @Transactional
  private void second() {}
}
JAVA
check_scan 1 java-no-transactional-private-method 1 --filter '^java-no-transactional-private-method$' src/TransactionScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/PrivateTransaction.java

# Service/Controller 分层门禁：抑制只作用于紧随其后的完整 import。
cat > src/ServiceImport.java <<'JAVA'
package com.example.service.impl;
import
  com.example.controller.dto.UserDTO;
class ServiceImport {}
JAVA
check_scan 1 java-no-service-to-controller-import 1 --filter '^java-no-service-to-controller-import$' src/ServiceImport.java
sed '/^import$/i\
// 已复核第三方契约依赖的兼容要求。\
// ast-grep-ignore: java-no-service-to-controller-import
' src/ServiceImport.java > src/AllowedImport.java
check_scan 0 java-no-service-to-controller-import 0 --filter '^java-no-service-to-controller-import$' src/AllowedImport.java
sed 's/^id: java-no-service-to-controller-import$/id: java-service-import-probe/' \
  vendor/ast-grep-rules/rules/java/architecture/java-no-service-to-controller-import.yml > probe-rules/service-import-probe.yml
check_scan 1 java-service-import-probe 1 --config probe-config.yml --filter '^(java-no-service-to-controller-import|java-service-import-probe)$' src/AllowedImport.java
sed 's/ast-grep-ignore: java-no-service-to-controller-import/ast-grep-ignore: unrelated-rule/' src/AllowedImport.java > src/WrongImport.java
check_scan 1 java-no-service-to-controller-import 1 --filter '^java-no-service-to-controller-import$' src/WrongImport.java
cat > src/ImportScope.java <<'JAVA'
package com.example.service;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-service-to-controller-import
import vendor.controller.Contract;
import com.example.controller.vo.UserVO;
class ImportScope {}
JAVA
check_scan 1 java-no-service-to-controller-import 1 --filter '^java-no-service-to-controller-import$' src/ImportScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/ServiceImport.java

# Controller/Mapper 分层门禁：抑制只作用于紧随其后的完整 import。
cat > src/ControllerImport.java <<'JAVA'
package com.example.controller.impl;
import
  com.example.mapper.dto.UserDTO;
class ControllerImport {}
JAVA
check_scan 1 java-no-controller-to-mapper-import 1 --filter '^java-no-controller-to-mapper-import$' src/ControllerImport.java
sed '/^import$/i\
// 已复核第三方契约依赖的兼容要求。\
// ast-grep-ignore: java-no-controller-to-mapper-import
' src/ControllerImport.java > src/AllowedMapperImport.java
check_scan 0 java-no-controller-to-mapper-import 0 --filter '^java-no-controller-to-mapper-import$' src/AllowedMapperImport.java
sed 's/^id: java-no-controller-to-mapper-import$/id: java-controller-import-probe/' \
  vendor/ast-grep-rules/rules/java/architecture/java-no-controller-to-mapper-import.yml > probe-rules/controller-import-probe.yml
check_scan 1 java-controller-import-probe 1 --config probe-config.yml --filter '^(java-no-controller-to-mapper-import|java-controller-import-probe)$' src/AllowedMapperImport.java
sed 's/ast-grep-ignore: java-no-controller-to-mapper-import/ast-grep-ignore: unrelated-rule/' src/AllowedMapperImport.java > src/WrongMapperImport.java
check_scan 1 java-no-controller-to-mapper-import 1 --filter '^java-no-controller-to-mapper-import$' src/WrongMapperImport.java
cat > src/MapperImportScope.java <<'JAVA'
package com.example.controller;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-controller-to-mapper-import
import vendor.mapper.Contract;
import com.example.mapper.vo.UserVO;
class MapperImportScope {}
JAVA
check_scan 1 java-no-controller-to-mapper-import 1 --filter '^java-no-controller-to-mapper-import$' src/MapperImportScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/ControllerImport.java

# Mapper/Service 分层门禁：抑制只作用于紧随其后的完整 import。
cat > src/MapperImport.java <<'JAVA'
package com.example.mapper.impl;
import
  com.example.service.dto.UserDTO;
class MapperImport {}
JAVA
check_scan 1 java-no-mapper-to-service-import 1 --filter '^java-no-mapper-to-service-import$' src/MapperImport.java
sed '/^import$/i\
// 已复核第三方契约依赖的兼容要求。\
// ast-grep-ignore: java-no-mapper-to-service-import
' src/MapperImport.java > src/AllowedServiceImport.java
check_scan 0 java-no-mapper-to-service-import 0 --filter '^java-no-mapper-to-service-import$' src/AllowedServiceImport.java
sed 's/^id: java-no-mapper-to-service-import$/id: java-mapper-import-probe/' \
  vendor/ast-grep-rules/rules/java/architecture/java-no-mapper-to-service-import.yml > probe-rules/mapper-import-probe.yml
check_scan 1 java-mapper-import-probe 1 --config probe-config.yml --filter '^(java-no-mapper-to-service-import|java-mapper-import-probe)$' src/AllowedServiceImport.java
sed 's/ast-grep-ignore: java-no-mapper-to-service-import/ast-grep-ignore: unrelated-rule/' src/AllowedServiceImport.java > src/WrongServiceImport.java
check_scan 1 java-no-mapper-to-service-import 1 --filter '^java-no-mapper-to-service-import$' src/WrongServiceImport.java
cat > src/ServiceImportScope.java <<'JAVA'
package com.example.mapper;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-mapper-to-service-import
import vendor.service.Contract;
import com.example.service.vo.UserVO;
class ServiceImportScope {}
JAVA
check_scan 1 java-no-mapper-to-service-import 1 --filter '^java-no-mapper-to-service-import$' src/ServiceImportScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/MapperImport.java

# Domain/Spring 门禁：抑制位于完整 import 开始行之前。
cat > src/DomainSpring.java <<'JAVA'
package com.example.domain.model;
import
  org.springframework.stereotype.Component;
@Component
class DomainSpring {}
JAVA
check_scan 1 java-no-domain-spring-import 1 --filter '^java-no-domain-spring-import$' src/DomainSpring.java
sed '/^import$/i\
// 已复核该 Spring 注解的兼容要求。\
// ast-grep-ignore: java-no-domain-spring-import
' src/DomainSpring.java > src/AllowedDomainSpring.java
check_scan 0 java-no-domain-spring-import 0 --filter '^java-no-domain-spring-import$' src/AllowedDomainSpring.java
sed 's/^id: java-no-domain-spring-import$/id: java-domain-spring-probe/' \
  vendor/ast-grep-rules/rules/java/ddd/java-no-domain-spring-import.yml > probe-rules/domain-spring-probe.yml
check_scan 1 java-domain-spring-probe 1 --config probe-config.yml --filter '^(java-no-domain-spring-import|java-domain-spring-probe)$' src/AllowedDomainSpring.java
sed 's/ast-grep-ignore: java-no-domain-spring-import/ast-grep-ignore: unrelated-rule/' src/AllowedDomainSpring.java > src/WrongDomainSpring.java
check_scan 1 java-no-domain-spring-import 1 --filter '^java-no-domain-spring-import$' src/WrongDomainSpring.java
cat > src/DomainSpringScope.java <<'JAVA'
package com.example.domain;
// 已复核该 Spring 注解的兼容要求。
// ast-grep-ignore: java-no-domain-spring-import
import org.springframework.stereotype.Component;
import org.springframework.context.ApplicationContext;
class DomainSpringScope {}
JAVA
check_scan 1 java-no-domain-spring-import 1 --filter '^java-no-domain-spring-import$' src/DomainSpringScope.java
check_scan 0 java-no-empty-catch 0 --filter '^java-no-empty-catch$' src/DomainSpring.java


# Rust 安全规则逐条验证选择、非阻断退出码和抑制隔离。
check_warning_rule rust-openssl-no-disabled-verification rs \
  'fn tls_config() { builder.set_verify(openssl::ssl::SslVerifyMode::NONE); }' \
  vendor/ast-grep-rules/rules/rust/security/rust-openssl-no-disabled-verification.yml
check_warning_rule rust-postgres-no-empty-password rs \
  'fn test1() { let mut config = postgres::Config::new(); config .host(std::env::var("HOST").expect("set HOST")) .user(std::env::var("USER").expect("set USER")) .password("") .port(std::env::var("PORT").expect("set PORT")); let (client, connection) = config.connect(NoTls); Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-postgres-no-empty-password.yml
check_warning_rule rust-reqwest-no-hardcoded-auth rs \
  'use reqwest::Client; async fn test1() -> Result<(), reqwest::Error> { let client = reqwest::Client::new(); let resp = client.delete("https://example.com").basic_auth("admin", Some("hardcoded-password")).send().await?; Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-reqwest-no-hardcoded-auth.yml
check_warning_rule rust-reqwest-no-invalid-tls rs \
  'reqwest::Client::builder().danger_accept_invalid_hostnames(true)' \
  vendor/ast-grep-rules/rules/rust/security/rust-reqwest-no-invalid-tls.yml
check_warning_rule rust-sqlx-no-empty-password rs \
  'use sqlx::mysql::{MySqlConnectOptions, MySqlConnection, MySqlPool, MySqlSslMode}; async fn test1() -> Result<(), sqlx::Error> { let conn = MySqlConnectOptions::new()  .host("localhost")  .username("root")  .password("")  .database("db")  .connect().await?;  use_connection(conn); Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-sqlx-no-empty-password.yml
check_warning_rule rust-sqlx-no-hardcoded-password rs \
  'use sqlx::mysql::{MySqlConnectOptions, MySqlConnection, MySqlPool, MySqlSslMode}; async fn test1() -> Result<(), sqlx::Error> { let conn = MySqlConnectOptions::new()  .host("localhost")  .username("root")  .password("password")  .database("db")  .connect().await?;  use_connection(conn); Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-sqlx-no-hardcoded-password.yml
check_warning_rule rust-tokio-postgres-no-empty-password rs \
  'async fn okTest2() -> Result<(), anyhow::Error> {   let (client, connection) = tokio_postgres::Config::new()     .host(shard_host_name.as_str())     .user("postgres")     .password("")     .dbname("ninja")     .keepalives_idle(std::time::Duration::from_secs(30))     .connect(NoTls)     .await     .map_err(|e| {         error!(log, "failed to connect to {}: {}", &shard_host_name, e);         Error::new(ErrorKind::Other, e)     })?;    tokio::spawn(async move {       if let Err(e) = connection.await {       tracing::error!("postgres db connection error: {}", e);       }   });    Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-tokio-postgres-no-empty-password.yml
check_warning_rule rust-tokio-postgres-no-hardcoded-password rs \
  'async fn okTest2() -> Result<(), anyhow::Error> {   let (client, connection) = tokio_postgres::Config::new()     .host(shard_host_name.as_str())     .user("postgres")     .password("myPassword")     .dbname("ninja")     .keepalives_idle(std::time::Duration::from_secs(30))     .connect(NoTls)     .await     .map_err(|e| {         error!(log, "failed to connect to {}: {}", &shard_host_name, e);         Error::new(ErrorKind::Other, e)     })?;    tokio::spawn(async move {       if let Err(e) = connection.await {       tracing::error!("postgres db connection error: {}", e);       }   });    Ok(()) }' \
  vendor/ast-grep-rules/rules/rust/security/rust-tokio-postgres-no-hardcoded-password.yml

echo '规则、快照、业务配置、规则选择、抑制范围及退出码验证通过。'
