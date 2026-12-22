# ast-grep-rules

[English](README.md) | 简体中文

供个人项目复用的 Java、Rust 等 ast-grep 规则。通过 Git submodule 引入，由业务项目逐条选择规则并固定 commit。

当前已收录 24 条规则，包含下方的 8 条 [Rust 安全规则](#rust-security-rules)。适用范围、复核建议和已知限制见下文。

## 规则索引

| 规则 ID                                                                           | 级别    | 用途                                         |
| --------------------------------------------------------------------------------- | ------- | -------------------------------------------- |
| [java-no-empty-catch](rules/java/correctness/java-no-empty-catch.yml)             | error   | 检查空 catch，包括仅含注释的块和多异常捕获   |
| [rust-no-tokio-unbounded-channel](rules/rust/rust-no-tokio-unbounded-channel.yml) | warning | 提醒复核 Tokio 无界 channel 的容量与背压控制 |
| [java-no-catch-throwable](rules/java/correctness/java-no-catch-throwable.yml) | warning | 复核宽泛的 Throwable 捕获 |
| [java-review-unused-local-variable](rules/java/correctness/java-review-unused-local-variable.yml) | warning | 复核后续没有同名引用的局部变量声明 |
| [rust-no-blocking-sleep-in-async](rules/rust/rust-no-blocking-sleep-in-async.yml) | warning | 复核异步函数、async 块中的阻塞 sleep |
| [rust-review-detached-spawn](rules/rust/rust-review-detached-spawn.yml) | warning | 复核直接丢弃的 spawn handle |
| [java-review-unbounded-executor](rules/java/correctness/java-review-unbounded-executor.yml) | warning | 复核三类线程池工厂的容量与背压 |
| [java-review-jackson-default-typing](rules/java/security/java-review-jackson-default-typing.yml) | warning | 复核 Jackson 旧 default typing API |
| [java-no-weak-cipher](rules/java/security/java-no-weak-cipher.yml) | error | 按项目显式采纳的策略阻断指定弱加密配置 |
| [java-no-return-in-finally](rules/java/correctness/java-no-return-in-finally.yml) | error | 阻断从 finally 退出所属执行作用域的 return |
| [java-no-empty-control-body](rules/java/correctness/java-no-empty-control-body.yml) | error | 阻断控制语句的分号空体 |
| [java-no-transactional-private-method](rules/java/spring/java-no-transactional-private-method.yml) | error | 在已确认代理模式范围内阻断 private 事务声明 |
| [java-no-service-to-controller-import](rules/java/architecture/java-no-service-to-controller-import.yml) | error | 按已采纳的包段约定阻断 Service 导入 Controller |
| [java-no-controller-to-mapper-import](rules/java/architecture/java-no-controller-to-mapper-import.yml) | error | 按已采纳的包段约定阻断 Controller 导入 Mapper |
| [java-no-mapper-to-service-import](rules/java/architecture/java-no-mapper-to-service-import.yml) | error | 按已采纳的包段约定阻断 Mapper 导入 Service |
| [java-no-domain-spring-import](rules/java/ddd/java-no-domain-spring-import.yml) | error | 按需阻断 Domain 导入 Spring 类型，含注解 |

## 快速接入

当前验证及 CI 固定使用 ast-grep **0.51.3**。其他版本尚未验证。

```bash
npm install --global @ast-grep/cli@0.51.3
ast-grep --version
```

在业务项目根目录添加 submodule，并提交 `.gitmodules` 和记录的 submodule commit。

```bash
git submodule add https://github.com/Orangex-position0/ast-grep-rules.git tools/ast-grep-rules
```

克隆业务项目后初始化 submodule。

```bash
git submodule update --init --recursive
```

业务项目根目录维护自己的 `sgconfig.yml`：

```yaml
ruleDirs:
    - tools/ast-grep-rules/rules
```

在业务项目现有的脚本或构建入口中维护一份启用 ID 清单，本地与 CI 使用同一个入口。例如选择这两条规则并扫描 `src`：

```bash
ast-grep scan --filter '^(java-no-empty-catch|rust-no-tokio-unbounded-channel)$' src
```

`ruleDirs` 发现规则，`--filter` 根据完整 ID 选择执行范围。必须保留正则的 `^`、`$` 和分组；不加 filter 会执行已加载的全部规则。升级 submodule 不会自动启用白名单以外的新规则。不要把 submodule 内的测试样例加入业务扫描范围。没有任何 ID 匹配时 CLI 报错，不应忽略该错误。

默认扫描发现任何已启用的 error 规则命中时退出码为 1；只有 warning 时退出码为 0。业务项目不要额外使用 `--error` 将所有 warning 升级为 error，除非有意采用更严格策略。

业务专属规则保留在业务项目目录，并在 `ruleDirs` 中另外加载。更新 submodule 后验证业务扫描结果再提交，回退时恢复原 commit。

## 仓库地图

```text
ast-grep-rules/
├── rules/                   # YAML 规则，按语言组织
│   ├── java/
│   │   ├── architecture/
│   │   ├── correctness/
│   │   ├── ddd/
│   │   ├── security/
│   │   └── spring/
│   └── rust/
├── rule-tests/              # 正反例、边界用例及匹配快照
│   ├── java/
│   ├── rust/
│   └── __snapshots__/
├── scripts/check.sh         # 本地与 CI 共用的验证入口
├── .github/workflows/ci.yml # GitHub Actions 验证
├── sgconfig.yml             # 本仓库规则开发和测试配置
├── AGENTS.md
├── README.md                # 英文说明
├── README.zh-CN.md          # 中文说明
├── CHANGELOG.md             # 规则变更记录
├── THIRD_PARTY_NOTICES.md   # 上游来源和许可说明
├── LICENSES/                # 第三方许可
└── LICENSE                  # MIT
```

通过上方规则索引定位 YAML；对应测试位于 `rule-tests/<language>/`，快照统一位于 `rule-tests/__snapshots__/`。测试配置指向 `rule-tests`，新增语言目录无需修改配置。新增规则同步更新中英文 README 和 [CHANGELOG](CHANGELOG.md)。

## 规则范围与例外

### java-no-empty-catch

仅检查 catch 块是否为空。只有注释也视为空；`throw`、日志、`return` 等处理语句不会命中。该规则不判断处理语句是否合理，也不禁止非空的 `catch (Throwable ...)` 或 `catch (NullPointerException ...)`。

确需忽略时，说明原因，并在 `catch` 所在行的前一行放置指定规则的抑制声明：

```java
try {
    closeResource();
}
// 资源可能已关闭，允许忽略重复关闭异常。
// ast-grep-ignore: java-no-empty-catch
catch (AlreadyClosedException e) {}
```

若 `catch` 和前一个块的右大括号在同一行，将注释放在该整行之前。抑制只针对下一行中的指定规则，原因由人工审查，规则本身不校验原因文字。

### rust-no-tokio-unbounded-channel

匹配 `tokio::sync::mpsc::unbounded_channel(...)` 和 `mpsc::unbounded_channel(...)`，包括显式泛型参数形式。有界 `channel(...)` 不命中。不自动替换为有界 channel，因为容量、发送 API 和背压需要业务决策。

已知限制：

- 直接导入函数后调用 `unbounded_channel(...)` 会漏报。
- 模块别名（例如 `queue::unbounded_channel(...)`）会漏报。
- 不解析名称来源，同名自定义 `mpsc` 模块会误报。
- 不承诺覆盖其他无界 channel API、函数指针、宏内调用或所有路径变体。

测试中的直接导入、别名样例记录当前“不命中”行为，并不表示这些写法符合规范；同名模块样例记录已知误报。

确有外部容量控制或遇到已知误报时，说明原因并抑制该调用：

```rust
// 发送方已有独立的配额控制。
// ast-grep-ignore: rust-no-tokio-unbounded-channel
let (tx, rx) = tokio::sync::mpsc::unbounded_channel::<Event>();
```

### java-no-catch-throwable

匹配显式类型为 `Throwable` 或 `java.lang.Throwable` 的 catch，包括带注解、final 参数和非空处理块。提醒复核是否确需同时捕获 Error 与 Exception；最外层异常隔离等场景可说明原因并指定规则抑制。

不做类型解析，同名自定义 `Throwable` 类型会误报，其他异常类型不在本规则范围内。空 Throwable catch 还会触发现有 `java-no-empty-catch`；抑制其中一条不会屏蔽另一条。

### java-review-unused-local-variable

Java 项目需要通过语法扫描发现可能未使用的局部变量时，可按需启用此 warning。它检查直接位于代码块内、只声明一个具名局部变量的语句。仅当同一块内的后续语句及其嵌套语句和表达式（包括 lambda 体）都没有同名标识符时才报告。匿名变量 `_`、多变量声明、字段、参数、循环头变量和 try-with-resources 声明不在范围内。

后续出现同名标识符就会跳过，包括只给变量赋值，或访问 `this.count` 这样的同名字段。规则不解析符号，不分析读写和控制流。以 Unicode 转义等不同写法表示的标识符不保证能按同一名称匹配。

收到诊断后请复核声明和初始化表达式。`load()` 等初始化调用可能有副作用，本规则不提供自动修复。确需保留时，说明原因，并在声明起始行的前一行添加 `// ast-grep-ignore: java-review-unused-local-variable`。匹配思路参考 [ast-grep 官方示例](https://ast-grep.github.io/catalog/java/no-unused-vars)。

### rust-no-blocking-sleep-in-async

检查 `async fn`、`async` / `async move` 块中直接调用 `std::thread::sleep(...)`。搜索不跨越嵌套同步函数、同步闭包边界，包括传给 `spawn_blocking` 的闭包。同步闭包内新建的 async 块按自己的异步作用域检查。

不覆盖直接导入、模块别名、间接调用及没有 async 块的异步闭包。异步代码中立即执行的同步闭包也会被排除，此语法检查不判断任意闭包的实际执行位置。不解析名称来源，不保证其他路径形式、宏内代码和其他同步 IO 的覆盖。应复核所属 runtime 的异步计时 API，不机械替换。

### rust-review-detached-spawn

检查带分号的独立 `tokio::spawn(...)` 语句，以及 `let _ = tokio::spawn(...)`，包括带类型声明的通配符绑定。保存、返回、传递或直接 await handle 不命中，无分号的块尾返回表达式不命中。

丢弃 JoinHandle 会分离任务，不会因此取消任务。warning 提醒复核生命周期与结果处理，不强制要求 join；有意分离可说明原因并抑制。不覆盖导入或别名调用、其他 spawn 路径（包括 `tokio::task::spawn`），以及保存后再丢弃的情况，不解析名称来源。自动补 `.await` 可能改变并发行为。

### java-review-unbounded-executor

匹配 `Executors` 或 `java.util.concurrent.Executors` 上 `newFixedThreadPool`、`newSingleThreadExecutor`、`newCachedThreadPool` 的全部重载。前两类使用无界队列，第三类会在无可用线程时继续创建线程，提醒复核背压和资源上限；有外部提交量控制时可说明原因并抑制。

其他 Executors 方法不在禁用范围内。static import 调用会漏报，同名自定义 `Executors` 类可能误报。队列容量、拒绝策略和生命周期需业务决策。

### java-review-jackson-default-typing

适用于仍使用旧 API 的 Jackson 2.x 项目，匹配接收者上 `enableDefaultTyping` 全部重载及 `enableDefaultTypingAsProperty` 调用。这些 API 从 Jackson 2.10 起弃用，推荐迁移到接受 `PolymorphicTypeValidator` 的 API。提醒复核输入可信度、允许类型与迁移路径，旧依赖可能需要先升级。

不解析接收者类型，同名自定义方法可能误报。命中不证明存在可利用漏洞，未命中也不证明配置安全。不检查 `activateDefaultTyping` 的校验器配置、`setDefaultTyping`、注解、方法引用及其他配置入口。兼容场景可说明原因并抑制，不自动选择类型白名单。

### java-no-weak-cipher

项目显式启用的安全门禁，级别为 `error`。匹配 `Cipher.getInstance` 全部重载的第一个直接字符串字面量参数，包括 provider 名称和 provider 对象形式。接收者为 `javax.crypto.Cipher`，或同文件显式 `import javax.crypto.Cipher` 后的简单名称 `Cipher`。

算法及模式忽略大小写，按完整变换字符串精确匹配：`DES`、`DESede`（3DES）、`RC4`、`ARCFOUR` 的裸算法名或 algorithm/mode/padding 形式，以及明确的 `AES/ECB/padding`。不会因为子串包含 DES/ECB 就匹配，例如 `DESedeWrap`、RSA 变换不纳入本规则。

首版不覆盖变量、常量、字符串拼接、static import、通配符 import、转义算法名、文本块及 provider 专属别名。仅写 `AES` 不命中，缺少模式时采用 provider 默认值，需另行复核。显式 import 只提供语法来源约束，不是类型解析；同名 `Cipher` 类型遮蔽仍可能误报。

门禁限制的是已采纳的 API 使用约定，不推断后续加密或解密用途。历史数据解密、协议兼容、测试向量等必要场景，说明原因并指定规则抑制。不自动替换算法；命中不证明存在可利用漏洞，未命中也不证明安全。

```java
// 历史数据解密，兼容期保留。
// ast-grep-ignore: java-no-weak-cipher
javax.crypto.Cipher.getInstance("DES");
```

### java-no-return-in-finally

显式启用的 `error` 门禁，检查 finally 中退出所属执行作用域的有值或无值 return，包括条件、循环及内嵌 try/catch 中的 return。这可能覆盖原始返回值或阻止异常继续传播。

搜索在 lambda、方法、构造器和类体边界停止。新建 lambda、匿名类/局部类方法或构造器内部的 return 不退出外层 finally，因此排除；这些内层作用域自己的 finally 仍独立检查。普通 try/catch 中、不位于 finally 内的 return 不命中。

此约定比 Error Prone Finally 检查默认的 warning 更严格。必要例外说明原因，并将具名抑制放在 return 所在行之前。不检查 throw，不自动修复；移动或删除 return 需要审查周围控制流。

```java
try {
    return calculate();
} finally {
    // 已复核覆盖原始结果的兼容行为。
    // ast-grep-ignore: java-no-return-in-finally
    return legacyResult();
}
```

### java-no-empty-control-body

显式启用的 `error` 门禁，检查 if/else、while、普通和增强 for、do/while 的直接语句体或分支仅为分号的情况，包含跨行和带注释的写法。不根据条件或变量名猜测空循环是否有意。

不检查空块 `{}`、for 头部分隔符、正常 do/while 的结尾分号、普通表达式语句结尾及无关的多余分号。外层控制体非空时，不因内层控制语句存在分号空体而报告外层；内层语句独立检查。

诊断定位到控制语句整体。跨行空体的原因说明和具名抑制放在控制语句开始行之前，而非体内分号之前；空 else 分支报告在所属 if 上。if 两个分支均为空时只报告该 if 一次。抑制该诊断不影响后续语句或其他规则。

```java
// 读取过程已完成所有工作，有意使用空循环。
// ast-grep-ignore: java-no-empty-control-body
while (read())
    ;
```

不自动修复：替换成空块可能保留原始逻辑错误，删除分号可能改变后续语句受控制的范围。

### java-no-transactional-private-method

显式启用的 `error` 门禁，前提是项目已确认采用 Spring **proxy** 事务模式，并将扫描范围限定到 bean 范围。AspectJ weaving 代码不应启用，混合模式项目需排除对应范围。规则不自动发现运行模式、bean 注册或实际事务状态。

匹配 private 方法直接声明的 `org.springframework.transaction.annotation.Transactional`，支持全限定注解或同文件显式 import 后的简单注解，覆盖无括号、空括号和有参数形式，不依赖注解与修饰符顺序。不覆盖 public/protected/包可见方法、仅类注解、组合注解、通配符 import、其他同名注解，以及 javax/jakarta 标准事务注解。

诊断表示该 private 方法的事务属性无法通过代理独立生效，不表示该方法一定没有事务：它可能参与外层已开启的事务。改成 public 也不能自动解决同类自调用，因此不提供自动修复。

显式 import 只是语法来源约束，同名 `Transactional` 注解遮蔽仍可能误报；未注册为 bean 的嵌套辅助类也不会自动排除。由业务项目控制扫描范围，必要例外说明原因并具名抑制。抑制放在方法声明开始之前，包括第一条注解之前：

```java
// 已复核该声明的特殊兼容要求。
// ast-grep-ignore: java-no-transactional-private-method
@Transactional(readOnly = true)
private void save() {}
```

### java-no-service-to-controller-import

项目采纳 Service → Controller 依赖边界后，按需启用此 `error` 门禁。源文件的 package 声明需包含完整小写包段 `service`；目标 import 指向完整小写包段 `controller` 或其子包。Controller 包内所有类型均受限制，包括 DTO、VO；不按类名或文件路径推断层次。

检查普通、通配符和 static 显式导入。不限制业务前缀，第三方含 `controller` 包段的导入也会命中。`services`、`myservice`、`controllers`、`Controller` 等近似名称不命中。跨层共享契约应放在 Controller 包以外。

这是语法约定，不做类型解析：小写类型 `controller` 后的嵌套类型可能被误判为包；限定名内部的特殊空白、注释及 Unicode 转义不在已验证范围内。不检查代码中的全限定引用、反射或间接依赖。采用其他分层命名的项目应自建规则。不提供自动修复。

必要例外需说明原因，指定规则的抑制注释放在 import 开始行之前，多行导入同样适用：

```java
package com.example.service;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-service-to-controller-import
import vendor.controller.Contract;
```

### java-no-controller-to-mapper-import

项目采纳 Controller → Mapper 依赖边界后，按需启用此 `error` 门禁。源文件的 package 声明需包含完整小写包段 `controller`；目标 import 指向完整小写包段 `mapper` 或其子包。Mapper 包内所有类型均受限制，包括 DTO、辅助类；不按类名或文件路径推断层次。

检查普通、通配符和 static 显式导入。不限制业务前缀，第三方含 `mapper` 包段的导入也会命中。`controllers`、`mycontroller`、`mappers`、`Mapper` 等近似名称不命中。跨层共享契约应放在 Mapper 包以外。

这是语法约定，不做类型解析：小写类型 `mapper` 后的嵌套类型可能被误判为包；限定名内部的特殊空白、注释及 Unicode 转义不在已验证范围内。不检查代码中的全限定引用、反射或间接依赖。采用其他分层命名的项目应自建规则。不提供自动修复。

必要例外需说明原因，指定规则的抑制注释放在 import 开始行之前，多行导入同样适用：

```java
package com.example.controller;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-controller-to-mapper-import
import vendor.mapper.Contract;
```

### java-no-mapper-to-service-import

项目采纳 Service → Mapper 的依赖方向、禁止反向导入后，按需启用此 `error` 门禁。启用前需确认 Mapper 职责；对象转换层也可能使用 mapper 包名，其依赖策略不一定相同。源文件的 package 声明需包含完整小写包段 `mapper`；目标 import 指向完整小写包段 `service` 或其子包。Service 包内所有类型均受限制，包括 DTO、辅助类；不按类名或文件路径推断层次。

检查普通、通配符和 static 显式导入。不限制业务前缀，第三方含 `service` 包段的导入也会命中。`mappers`、`mymapper`、`services`、`Service` 等近似名称不命中。跨层共享契约应放在 Service 包以外。

这是语法约定，不做类型解析：小写类型 `service` 后的嵌套类型可能被误判为包；限定名内部的特殊空白、注释及 Unicode 转义不在已验证范围内。不检查代码中的全限定引用、反射或间接依赖。采用其他分层命名的项目应自建规则。不提供自动修复。

必要例外需说明原因，指定规则的抑制注释放在 import 开始行之前，多行导入同样适用：

```java
package com.example.mapper;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-mapper-to-service-import
import vendor.service.Contract;
```

### java-no-domain-spring-import

项目要求 Domain 与 Spring 完全解耦后，按需启用此 `error` 门禁。规则位于 `rules/java/ddd/`，采用 DDD 不代表自动启用。源 package 需包含完整小写包段 `domain`，不限定业务前缀；禁止普通、通配符及 static 显式导入精确包前缀 `org.springframework` 下的所有类型，包括注解。不按类名或文件路径推断层次。

`org.springframeworkx`、`vendor.org.springframework` 等近似前缀不命中。JPA、Hibernate、Bean Validation 的导入不在本条范围，其策略仍需独立确认。这是 import 边界检查，不做类型解析；不检查代码中的全限定引用（含注解）、反射或间接依赖。限定名内部特殊空白、注释及 Unicode 转义不在已验证范围内。不提供自动修复。

必要例外需说明原因，并在 import 开始行之前按完整规则 ID 抑制：

```java
package com.example.domain;
// 已复核该 Spring 注解的兼容要求。
// ast-grep-ignore: java-no-domain-spring-import
import org.springframework.stereotype.Component;
```

全部规则均不提供自动修复。避免使用不带 ID 的抑制声明，以免屏蔽同一行的其他规则。

## 开发与验证

在本仓库根目录运行：

```bash
./scripts/check.sh
```

验证脚本先检查规则 ID 唯一、规则与测试一一对应，以及每份测试至少包含一个命中和一个不命中用例；再运行 `ast-grep test`（含快照），并检查业务项目配置、规则选择、退出码和抑制范围。更新快照使用 `ast-grep test --update-all`，更新后检查匹配范围变化，再运行验证脚本。CI 使用相同验证入口和 CLI 版本。

元信息检查沿用固定文件格式：每个 `.yml` / `.yaml` 文件一个 YAML 文档，一个未加引号的顶层 `id: rule-id`（小写字母开头，后续可包含小写字母、数字和连字符）。每条规则对应一份测试；测试使用 `valid:`、`invalid:` 块列表，列表项以两格缩进加 `- ` 开始。不符合该格式时检查会报错；YAML 语法和实际匹配行为仍由 ast-grep 验证。快照目录不参与规则与测试 ID 的对应检查。

每条规则包含稳定且全仓库唯一的 ID、YAML、正反例与边界测试、匹配快照，以及本文中的范围和限制说明。删除或重命名 ID 时提供迁移说明。

## 参考与许可

- [ast-grep 配置](https://ast-grep.github.io/reference/sgconfig)
- [规则选择](https://ast-grep.github.io/reference/cli/scan)
- [规则测试](https://ast-grep.github.io/guide/test-rule)
- [规则抑制](https://ast-grep.github.io/guide/project/lint-rule.html)

[MIT License](LICENSE)

改编的 Rust 规则及配套测试与快照的来源、修改记录和 Apache-2.0 许可见 [第三方许可说明](THIRD_PARTY_NOTICES.md)。

## Rust security rules

本批新增 8 条可逐条选择的 warning，无自动修复，不自动进入业务项目白名单。

| ID | 检查内容 |
| --- | --- |
| [rust-openssl-no-disabled-verification](rules/rust/security/rust-openssl-no-disabled-verification.yml) | 请复核 OpenSSL 关闭对端证书校验的配置。 |
| [rust-postgres-no-empty-password](rules/rust/security/rust-postgres-no-empty-password.yml) | 请复核 postgres 显式空密码是否符合认证策略。 |
| [rust-reqwest-no-hardcoded-auth](rules/rust/security/rust-reqwest-no-hardcoded-auth.yml) | 不要在 reqwest 请求中硬编码认证密码或令牌。 |
| [rust-reqwest-no-invalid-tls](rules/rust/security/rust-reqwest-no-invalid-tls.yml) | 请勿在生产 HTTPS 客户端中关闭证书或主机名校验。 |
| [rust-sqlx-no-empty-password](rules/rust/security/rust-sqlx-no-empty-password.yml) | 请复核 SQLx 显式空密码是否符合认证策略。 |
| [rust-sqlx-no-hardcoded-password](rules/rust/security/rust-sqlx-no-hardcoded-password.yml) | 不要在 SQLx 连接选项中硬编码密码。 |
| [rust-tokio-postgres-no-empty-password](rules/rust/security/rust-tokio-postgres-no-empty-password.yml) | 请复核 tokio-postgres 显式空密码是否符合认证策略。 |
| [rust-tokio-postgres-no-hardcoded-password](rules/rust/security/rust-tokio-postgres-no-hardcoded-password.yml) | 不要在 tokio-postgres 连接配置中硬编码密码。 |

### 范围和例外

- SQLx 两条检查 MySQL/PostgreSQL ConnectOptions；postgres 一条检查同步 Config；tokio-postgres 两条检查异步 Config。它们不是所有 `.password()` 调用或连接 URL 的全局扫描器。
- 空密码只作认证策略复核，peer、证书等认证可能合理；硬编码检查含部分前序赋值关系，不提供跨文件数据流分析。测试凭证或占位符需具名抑制，真实泄露还需轮换。
- reqwest TLS 规则沿用上游以 `reqwest::Client::builder()` 起始的表达式约束。链式调用受支持，拆成 Builder 变量、导入 Client 简写及 blocking Client 可能漏报；同名局部模块仍可能误报。false 不命中，动态布尔值不推导。
- reqwest 认证规则检测部分 Client 来源及 basic_auth/bearer_auth 写法；不覆盖所有 RequestBuilder 来源、Authorization 头或封装函数。
- OpenSSL 保留旧 SSL_VERIFY_NONE 模式并新增完整路径、直接导入或别名导入的 SslVerifyMode::NONE。grouped use、glob、变量保存模式等未扩展；导入关系仅为语法检查，不证明接收者类型或排除局部遮蔽。服务器是否需要验证客户端证书取决于认证设计，不把所有 NONE 配置视为漏洞。
- 不自动修复 TLS 或密码配置。测试、自签名证书与本地环境需要复核；生产应配置正确的信任根，而非直接忽略证书错误。

### 来源、API 与验证

参考 [ast-grep-essentials](https://github.com/coderabbitai/ast-grep-essentials) 的 `7312010`；规则与测试映射、修改及许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。本批改编文件保留 Apache-2.0，不将其改标为 MIT。

本次核对官方 [reqwest ClientBuilder](https://docs.rs/reqwest/latest/reqwest/struct.ClientBuilder.html) 与 [OpenSSL SslVerifyMode](https://docs.rs/openssl/latest/openssl/ssl/struct.SslVerifyMode.html) 的 API；并不代表编译验证全部 crate 版本和 TLS 后端。测试为 ast-grep 语法输入，不要求 fixture 是可编译的完整业务程序。

每条有正反例与快照；统一入口 `./scripts/check.sh` 还检查逐条选择、warning 退出码、具名抑制及抑制隔离。
