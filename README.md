# ast-grep-rules

English | [简体中文](README.zh-CN.md)

Reusable ast-grep rules for personal Java, Rust and more projects. Import this repository as a Git submodule, pin its commit, and select rules individually in each consuming project.

Twenty-four rules are currently included, including the eight [Rust security rules](#rust-security-rules). Coverage limits and review-only diagnostics are described below.

## Rule index

| Rule ID                                                                           | Severity | Purpose                                                                  |
| --------------------------------------------------------------------------------- | -------- | ------------------------------------------------------------------------ |
| [java-no-empty-catch](rules/java/correctness/java-no-empty-catch.yml)             | error    | Detect empty catch blocks, including comment-only blocks and multi-catch |
| [rust-no-tokio-unbounded-channel](rules/rust/rust-no-tokio-unbounded-channel.yml) | warning  | Review capacity and backpressure for Tokio unbounded channels            |
| [java-no-catch-throwable](rules/java/correctness/java-no-catch-throwable.yml) | warning | Review broad Throwable catches |
| [java-review-unused-local-variable](rules/java/correctness/java-review-unused-local-variable.yml) | warning | Review local declarations with no later reference by name |
| [rust-no-blocking-sleep-in-async](rules/rust/rust-no-blocking-sleep-in-async.yml) | warning | Review blocking sleep in async functions and blocks |
| [rust-review-detached-spawn](rules/rust/rust-review-detached-spawn.yml) | warning | Review directly discarded spawn handles |
| [java-review-unbounded-executor](rules/java/correctness/java-review-unbounded-executor.yml) | warning | Review capacity and backpressure of three executor factories |
| [java-review-jackson-default-typing](rules/java/security/java-review-jackson-default-typing.yml) | warning | Review legacy Jackson default typing APIs |
| [java-no-weak-cipher](rules/java/security/java-no-weak-cipher.yml) | error | Block selected weak cipher transformations under an opt-in project policy |
| [java-no-return-in-finally](rules/java/correctness/java-no-return-in-finally.yml) | error | Block returns that exit a finally block |
| [java-no-empty-control-body](rules/java/correctness/java-no-empty-control-body.yml) | error | Block semicolon-only control bodies |
| [java-no-transactional-private-method](rules/java/spring/java-no-transactional-private-method.yml) | error | Reject private Spring transaction declarations in confirmed proxy scope |
| [java-no-service-to-controller-import](rules/java/architecture/java-no-service-to-controller-import.yml) | error | Enforce an adopted service-to-controller import boundary |
| [java-no-controller-to-mapper-import](rules/java/architecture/java-no-controller-to-mapper-import.yml) | error | Enforce an adopted controller-to-mapper import boundary |
| [java-no-mapper-to-service-import](rules/java/architecture/java-no-mapper-to-service-import.yml) | error | Enforce an adopted mapper-to-service import boundary |
| [java-no-domain-spring-import](rules/java/ddd/java-no-domain-spring-import.yml) | error | Enforce an adopted Domain/Spring import boundary, including annotations |

## Quickstart

Local verification and CI use ast-grep **0.51.3**. Other versions have not been verified.

```bash
npm install --global @ast-grep/cli@0.51.3
ast-grep --version
```

From the consuming project's root, add this repository as a submodule and commit `.gitmodules` and the submodule revision.

```bash
git submodule add https://github.com/Orangex-position0/ast-grep-rules.git tools/ast-grep-rules
```

After cloning the consuming project, initialize its submodules.

```bash
git submodule update --init --recursive
```

Create a `sgconfig.yml` in the consuming project's root:

```yaml
ruleDirs:
    - tools/ast-grep-rules/rules
```

Maintain one list of enabled rule IDs in the project's existing script or build entry point. Use that same entry point locally and in CI. For example, select two rules and scan `src`:

```bash
ast-grep scan --filter '^(java-no-empty-catch|rust-no-tokio-unbounded-channel)$' src
```

`ruleDirs` discovers rules; `--filter` selects them by full ID. Keep the `^`, `$`, and grouping in the expression. Omitting the filter runs all loaded rules. Updating the submodule does not enable rules outside this allowlist. Exclude the submodule's test fixtures from business code scans. If no ID matches the filter, the CLI reports an error; do not ignore it.

A default scan exits with code 1 when any enabled error rule reports a match, or code 0 when only warnings are found. Avoid `--error`, which promotes all warnings to errors, unless that stricter policy is intentional.

Keep project-specific rules in the consuming project and add their directory to `ruleDirs`. After updating the submodule, verify the consuming project's scan before committing. To roll back, restore the previous submodule commit.

## Repository map

```text
ast-grep-rules/
├── rules/                   # YAML rules organized by language
│   ├── java/
│   │   ├── architecture/
│   │   ├── correctness/
│   │   ├── ddd/
│   │   ├── security/
│   │   └── spring/
│   └── rust/
├── rule-tests/              # Cases, boundary checks, and match snapshots
│   ├── java/
│   ├── rust/
│   └── __snapshots__/
├── scripts/check.sh         # Shared local and CI verification entry point
├── .github/workflows/ci.yml # GitHub Actions verification
├── sgconfig.yml             # Rule development and test configuration
├── AGENTS.md
├── README.md                # English documentation
├── README.zh-CN.md          # Chinese documentation
├── CHANGELOG.md             # Rule changes
├── THIRD_PARTY_NOTICES.md   # Upstream sources and license notices
├── LICENSES/                # Third-party licenses
└── LICENSE                  # MIT
```

Use the rule index above to find YAML files. Tests live in `rule-tests/<language>/`, with shared snapshots in `rule-tests/__snapshots__/`. The test configuration points to `rule-tests`, so new language directories are discovered without configuration changes. When adding rules, update both READMEs and the [changelog](CHANGELOG.md).

## Rule scope and exceptions

### java-no-empty-catch

Checks whether a catch block is empty. Comment-only blocks also match. Statements such as `throw`, logging, or `return` prevent a match. The rule does not judge whether those statements handle the exception correctly, nor does it prohibit nonempty `catch (Throwable ...)` or `catch (NullPointerException ...)` blocks.

If ignoring the exception is intentional, explain why and place the rule-specific suppression immediately before the line containing `catch`:

```java
try {
    closeResource();
}
// 资源可能已关闭，允许忽略重复关闭异常。
// ast-grep-ignore: java-no-empty-catch
catch (AlreadyClosedException e) {}
```

If `catch` shares a line with the preceding closing brace, place the comment before that whole line. Suppression applies to the specified rule on the next line. Reasons are reviewed manually; the rule does not validate their wording.

### rust-no-tokio-unbounded-channel

Matches `tokio::sync::mpsc::unbounded_channel(...)` and `mpsc::unbounded_channel(...)`, including explicit generic arguments. Bounded `channel(...)` calls do not match. It does not automatically replace calls with bounded channels: capacity, send APIs, and backpressure require application decisions.

Known limitations:

- Directly imported `unbounded_channel(...)` calls are missed.
- Module aliases, such as `queue::unbounded_channel(...)`, are missed.
- Names are not resolved; a custom module named `mpsc` can produce false positives.
- Other unbounded channel APIs, function pointers, macro contents, and all path variants are outside the coverage guarantee.

Direct-import and alias test cases preserve the current nonmatching behavior; they do not endorse these patterns. The custom-module case records a known false positive.

For an externally controlled capacity or a known false positive, explain the reason and suppress that call:

```rust
// 发送方已有独立的配额控制。
// ast-grep-ignore: rust-no-tokio-unbounded-channel
let (tx, rx) = tokio::sync::mpsc::unbounded_channel::<Event>();
```

### java-no-catch-throwable

Matches catch clauses whose explicit type is `Throwable` or `java.lang.Throwable`, including annotated or final parameters and nonempty handlers. Review whether catching errors as well as exceptions is necessary. Top-level exception isolation may be intentional; explain and suppress the specific rule when appropriate.

No type resolution is performed: a custom type named `Throwable` produces a known false positive. Other exception types are outside this rule. An empty Throwable catch can also trigger `java-no-empty-catch`; suppressing one rule leaves the other active.

### java-review-unused-local-variable

Enable this warning when a Java project needs a syntax-based check for overlooked local variables. It matches a declaration of one named local variable directly in a block when no identifier with the same spelling appears in a later statement of that block. It searches nested statements and expressions, including lambda bodies. Unnamed variables (`_`), multiple declarators, fields, parameters, loop-header variables, and try-with-resources declarations are outside its scope.

Any later identifier with the same spelling suppresses the warning, including an assignment target or an unrelated field such as `this.count`. The rule does not resolve symbols, track reads, or analyze control flow. Identifiers written with alternate spellings such as Unicode escapes are outside the matching guarantee.

Review the declaration and its initializer before making changes. An initializer such as `load()` may have side effects, so the rule offers no automatic fix. For an intentional declaration, explain the reason and place `// ast-grep-ignore: java-review-unused-local-variable` immediately before the line where it starts. See the [ast-grep catalog example](https://ast-grep.github.io/catalog/java/no-unused-vars) for the original idea.

### rust-no-blocking-sleep-in-async

Matches direct `std::thread::sleep(...)` calls inside `async fn` and `async` / `async move` blocks. Nested synchronous functions and closures stop the scope search, including closures passed to `spawn_blocking`. An async block nested inside a synchronous closure is checked on its own.

Direct imports, module aliases, indirect calls, and async closures without an async block are not covered. A synchronous closure invoked immediately inside async code is also excluded; this syntax check does not determine where arbitrary closures execute. Names are not resolved, and other path variants, macro contents, and other blocking IO are not guaranteed. Review the runtime's asynchronous timer rather than mechanically replacing the call.

### rust-review-detached-spawn

Matches `tokio::spawn(...)` as a semicolon-terminated standalone statement and `let _ = tokio::spawn(...)`, including a typed wildcard binding. Saving, returning, passing, or directly awaiting the handle does not match. A block-tail expression without a semicolon is a return value and does not match.

Dropping a JoinHandle detaches the task; it does not cancel it. The warning asks for lifecycle and result-handling review, not a mandatory join. Intentional detachment can be explained and suppressed. Imported or aliased calls, other spawn paths (including `tokio::task::spawn`), and saving a handle before dropping it are outside coverage. Names are not resolved. Automatically adding `.await` could change concurrency.

### java-review-unbounded-executor

Matches all overloads of `newFixedThreadPool`, `newSingleThreadExecutor`, and `newCachedThreadPool` on `Executors` or `java.util.concurrent.Executors`. The first two use unbounded queues; the third may create more threads when none are available. Review backpressure and resource limits. Externally controlled submission rates can justify a suppression.

Other Executors methods are not prohibited. Static imports are missed, and custom classes named `Executors` can produce false positives. Queue capacity, rejection policy, and lifecycle require application decisions.

### java-review-jackson-default-typing

For Jackson 2.x projects still using legacy APIs, matches receiver calls to all overloads of `enableDefaultTyping` and to `enableDefaultTypingAsProperty`. These APIs were deprecated in Jackson 2.10 in favor of APIs accepting a `PolymorphicTypeValidator`. Review input trust, allowed types, and migration; older dependencies may require an upgrade first.

Receiver types are not resolved, so unrelated methods with these names can produce false positives. A match does not establish an exploitable vulnerability; no match does not establish safety. Validator settings in `activateDefaultTyping`, `setDefaultTyping`, annotations, method references, and other configuration paths are outside this rule. Compatibility exceptions can be explained and suppressed. An allowlist cannot be chosen automatically.

### java-no-weak-cipher

An opt-in project security gate with severity `error`. Matches the first direct string literal argument of every `Cipher.getInstance` overload, including provider-name and provider-object variants. The receiver must be `javax.crypto.Cipher`, or `Cipher` in a file containing an explicit `import javax.crypto.Cipher`.

Algorithm and mode matching is case-insensitive and anchored to the whole transformation: `DES`, `DESede` (3DES), `RC4`, and `ARCFOUR`, either bare or in an algorithm/mode/padding form, plus explicit `AES/ECB/padding`. It does not match arbitrary substrings such as `DESedeWrap`, nor unrelated uses of ECB such as RSA transformations.

Variables, constants, concatenated strings, static imports, wildcard imports, escaped algorithm names, text blocks, and provider-specific aliases are outside the first version's coverage. Bare `AES` is not flagged: an omitted mode uses provider defaults and requires separate review. Explicit imports are only syntactic evidence; a shadowing type named `Cipher` can still produce false positives.

The gate restricts the selected APIs, not inferred encryption/decryption flows. Necessary legacy decryption, protocol compatibility, and test-vector cases may explain the reason and suppress this rule. No algorithm is replaced automatically. A match does not establish exploitability, and no match does not establish security.

```java
// 历史数据解密，兼容期保留。
// ast-grep-ignore: java-no-weak-cipher
javax.crypto.Cipher.getInstance("DES");
```

### java-no-return-in-finally

An opt-in `error` gate for returns that exit the execution scope owning a `finally` block. Matches both `return value` and bare `return`, including branches, loops, and nested try/catch blocks within finally. Such returns can replace the original return value or prevent an exception from propagating.

Scope search stops at lambdas, methods, constructors, and class bodies. A return inside a new lambda, anonymous/local class method, or constructor does not exit the outer finally and is excluded. A finally belonging to that inner execution scope is checked independently. Ordinary try/catch returns outside finally do not match.

This is stricter than Error Prone's default warning for its Finally check. Necessary exceptions require an explanation and a rule-specific suppression immediately before the return line. The rule does not inspect throws or perform automatic fixes; moving or removing a return requires reviewing the surrounding control flow.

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

An opt-in `error` gate for `if`/`else`, `while`, ordinary/enhanced `for`, and `do`/`while` bodies consisting only of a semicolon. Checks the direct body or branch field, including multiline and commented forms. It does not infer whether an empty loop was intentional from condition or variable names.

Excludes empty blocks `{}`, separators in a for header, the required do/while terminator, normal expression-statement terminators, and unrelated extra semicolons. A nonempty outer control body does not match merely because a nested control statement has an empty body; that nested statement is checked independently.

Diagnostics cover the offending control statement. For a multiline body, put the explanation and rule-specific suppression before the control statement's starting line, not before the body semicolon. An empty else branch is reported on its enclosing if. If both branches are empty, that if produces one diagnostic. Suppression covers that statement's diagnostic, not later statements or unrelated rules.

```java
// 读取过程已完成所有工作，有意使用空循环。
// ast-grep-ignore: java-no-empty-control-body
while (read())
    ;
```

No automatic fix is provided: replacing the semicolon with an empty block may preserve a bug, and removing it can change which statements are controlled by the condition.

### java-no-transactional-private-method

An opt-in `error` gate for projects that have confirmed Spring **proxy** transaction mode and restricted scanning to their bean scope. Do not enable it for AspectJ weaving code; mixed-mode projects must exclude that scope. The rule does not discover runtime mode, bean registration, or active transactions.

Matches a private method directly annotated with `org.springframework.transaction.annotation.Transactional`, either fully qualified or via an explicit import in the same file. Supports marker, empty-argument, and configured annotations regardless of modifier order. Public, protected, package-visible methods, class-only annotations, composed annotations, wildcard imports, other same-named annotations, and javax/jakarta transaction annotations are outside coverage.

The diagnostic says the private method's transaction attributes cannot independently take effect through a proxy. It does not say the method runs without a transaction: an outer transaction may already be active. Making it public would not fix same-class self-invocation, so no automatic fix is provided.

Explicit imports are only syntactic evidence; a shadowing annotation named `Transactional` can produce false positives. Nested helpers that are not beans are not automatically excluded either. Restrict the consuming project's scan and explain necessary exceptions. Suppression goes before the method declaration starts, including before its first annotation:

```java
// 已复核该声明的特殊兼容要求。
// ast-grep-ignore: java-no-transactional-private-method
@Transactional(readOnly = true)
private void save() {}
```

### java-no-service-to-controller-import

An opt-in `error` gate for projects that adopt the Service → Controller dependency boundary. The source file's package must contain a complete lowercase `service` segment; imports must refer to a complete lowercase `controller` segment or its subpackages. All imported types are covered, including DTOs and VOs. Class names and file paths do not establish layer membership.

Checks explicit ordinary, wildcard, and static imports. No business prefix is required: imports from third-party packages containing `controller` also match. Similar segments such as `services`, `myservice`, `controllers`, or `Controller` do not match. Shared contracts should live outside the Controller package.

This is a syntactic convention, not type resolution. A lowercase type named `controller` followed by a nested type can be mistaken for a package; unusual spacing/comments within qualified names and Unicode escapes are outside the verified coverage. Fully qualified references in code, reflection, and indirect dependencies are not checked. Projects with different layer names need their own rules. No automatic fix is provided.

Explain exceptions and place the rule-specific suppression immediately before the import, including before the first line of a multiline import:

```java
package com.example.service;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-service-to-controller-import
import vendor.controller.Contract;
```

### java-no-controller-to-mapper-import

An opt-in `error` gate for projects that adopt the Controller → Mapper dependency boundary. The source file's package must contain a complete lowercase `controller` segment; imports must refer to a complete lowercase `mapper` segment or its subpackages. All imported types are covered, including DTOs and helper types. Class names and file paths do not establish layer membership.

Checks explicit ordinary, wildcard, and static imports. No business prefix is required: imports from third-party packages containing `mapper` also match. Similar segments such as `controllers`, `mycontroller`, `mappers`, or `Mapper` do not match. Shared contracts should live outside the Mapper package.

This is a syntactic convention, not type resolution. A lowercase type named `mapper` followed by a nested type can be mistaken for a package; unusual spacing/comments within qualified names and Unicode escapes are outside the verified coverage. Fully qualified references in code, reflection, and indirect dependencies are not checked. Projects with different layer names need their own rules. No automatic fix is provided.

Explain exceptions and place the rule-specific suppression immediately before the import, including before the first line of a multiline import:

```java
package com.example.controller;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-controller-to-mapper-import
import vendor.mapper.Contract;
```

### java-no-mapper-to-service-import

An opt-in `error` gate for projects that adopt the Service → Mapper dependency direction and prohibit reverse imports. Confirm the Mapper layer’s responsibilities before enabling it: a package named `mapper` may also contain object converters whose dependency policy differs. The source file's package must contain a complete lowercase `mapper` segment; imports must refer to a complete lowercase `service` segment or its subpackages. All imported types are covered, including DTOs and helper types. Class names and file paths do not establish layer membership.

Checks explicit ordinary, wildcard, and static imports. No business prefix is required: imports from third-party packages containing `service` also match. Similar segments such as `mappers`, `mymapper`, `services`, or `Service` do not match. Shared contracts should live outside the Service package.

This is a syntactic convention, not type resolution. A lowercase type named `service` followed by a nested type can be mistaken for a package; unusual spacing/comments within qualified names and Unicode escapes are outside the verified coverage. Fully qualified references in code, reflection, and indirect dependencies are not checked. Projects with different layer names need their own rules. No automatic fix is provided.

Explain exceptions and place the rule-specific suppression immediately before the import, including before the first line of a multiline import:

```java
package com.example.mapper;
// 已复核第三方契约依赖的兼容要求。
// ast-grep-ignore: java-no-mapper-to-service-import
import vendor.service.Contract;
```

### java-no-domain-spring-import

An opt-in `error` gate for projects that require their Domain layer to be independent of Spring. Stored in `rules/java/ddd/`; adopting DDD does not automatically enable it. The source package must contain a complete lowercase `domain` segment, with no business prefix restriction. Matches explicit imports of all types under the exact `org.springframework` package prefix, including annotations, through ordinary, wildcard, and static imports. Class names and file paths do not determine layer membership.

Prefixes such as `org.springframeworkx` and `vendor.org.springframework` do not match. JPA, Hibernate, and Bean Validation imports are outside this rule; their adoption policies require separate decisions. This is an import boundary check, not type resolution. Fully qualified references in code (including annotations), reflection, indirect dependencies, and unusual spacing/comments or Unicode escapes within qualified names are outside verified coverage. No automatic fix is provided.

Explain exceptions and suppress the complete rule ID before the first line of the import:

```java
package com.example.domain;
// 已复核该 Spring 注解的兼容要求。
// ast-grep-ignore: java-no-domain-spring-import
import org.springframework.stereotype.Component;
```

None of the included rules provides an automatic fix. Avoid suppressions without a rule ID, which can hide other diagnostics on the same line.

## Development and verification

Run from this repository's root:

```bash
./scripts/check.sh
```

The script first checks unique rule IDs, one-to-one rule/test coverage, and at least one matching and one nonmatching case per test. It then runs `ast-grep test` with snapshots and checks consuming-project configuration, rule selection, exit codes, and suppression scope. To update snapshots, run `ast-grep test --update-all`, review changes to matched ranges, then rerun the check script. CI uses the same entry point and CLI version.

Metadata checks use a fixed file format: one YAML document per `.yml` / `.yaml` file, with one unquoted top-level `id: rule-id` (starting with a lowercase letter, followed by lowercase letters, digits, or hyphens). Each rule has one test file. Tests use `valid:` and `invalid:` block lists with entries beginning with two spaces and `- `. Other formats fail the check; ast-grep still validates YAML syntax and matching behavior. Snapshot directories are excluded from rule/test ID checks.

Each rule needs a stable, repository-wide unique ID, YAML, matching and nonmatching cases, boundary cases, match snapshots, and scope and limitation documentation here. Provide migration instructions when deleting or renaming IDs.

## References and license

- [ast-grep configuration](https://ast-grep.github.io/reference/sgconfig)
- [Rule selection](https://ast-grep.github.io/reference/cli/scan)
- [Rule tests](https://ast-grep.github.io/guide/test-rule)
- [Rule suppression](https://ast-grep.github.io/guide/project/lint-rule.html)

[MIT License](LICENSE)

For the source, modifications, and Apache-2.0 terms of the adapted Rust rules and their fixtures, see [Third-party notices](THIRD_PARTY_NOTICES.md).

## Rust security rules

Eight opt-in warning rules, without automatic fixes or changes to consumers' rule allowlists.

| ID | Scope |
| --- | --- |
| [rust-openssl-no-disabled-verification](rules/rust/security/rust-openssl-no-disabled-verification.yml) | OpenSSL verification disabled |
| [rust-postgres-no-empty-password](rules/rust/security/rust-postgres-no-empty-password.yml) | postgres explicit empty password |
| [rust-reqwest-no-hardcoded-auth](rules/rust/security/rust-reqwest-no-hardcoded-auth.yml) | reqwest hardcoded Basic/Bearer credentials |
| [rust-reqwest-no-invalid-tls](rules/rust/security/rust-reqwest-no-invalid-tls.yml) | reqwest certificate/hostname verification disabled |
| [rust-sqlx-no-empty-password](rules/rust/security/rust-sqlx-no-empty-password.yml) | SQLx explicit empty password |
| [rust-sqlx-no-hardcoded-password](rules/rust/security/rust-sqlx-no-hardcoded-password.yml) | SQLx hardcoded password |
| [rust-tokio-postgres-no-empty-password](rules/rust/security/rust-tokio-postgres-no-empty-password.yml) | tokio-postgres explicit empty password |
| [rust-tokio-postgres-no-hardcoded-password](rules/rust/security/rust-tokio-postgres-no-hardcoded-password.yml) | tokio-postgres hardcoded password |

### Boundaries and exceptions

- SQLx targets MySQL/PostgreSQL ConnectOptions; postgres and tokio-postgres target their respective Config APIs. Connection URLs and arbitrary password methods are not covered. Empty passwords may be legitimate with external authentication.
- Hardcoded-credential rules cover selected literal and preceding-assignment forms, not interprocedural dataflow. Test placeholders may need named suppression; actual leaked credentials also require rotation.
- reqwest TLS matching retains the upstream expression prefix `reqwest::Client::builder()`: chained calls are covered; split Builder variables, imported Client shorthand and blocking clients may be missed. Local module shadowing can cause false positives. Literal false is safe; dynamic booleans are not evaluated.
- reqwest authentication covers selected Client/basic_auth/bearer_auth forms, not all RequestBuilder origins or custom Authorization headers.
- OpenSSL retains legacy SSL_VERIFY_NONE forms and adds qualified, directly imported and aliased SslVerifyMode::NONE. Grouped/glob imports and modes stored in variables are not expanded. Imports do not prove receiver types or resolve shadowing. Disabling client-certificate verification on a server is not necessarily a vulnerability: review the authentication design.
- No automatic rewrites: review local/test/self-signed TLS exceptions and configure trust roots where appropriate.

### Provenance and validation

Adapted from ast-grep-essentials `7312010`; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for ID mapping, changes and Apache-2.0 terms. These adaptations are not relicensed solely under MIT.

API references checked: [reqwest ClientBuilder](https://docs.rs/reqwest/latest/reqwest/struct.ClientBuilder.html) and [OpenSSL SslVerifyMode](https://docs.rs/openssl/latest/openssl/ssl/struct.SslVerifyMode.html). Fixtures validate syntax matching, not compilation against every crate version or TLS backend.

Each rule has positive/negative fixtures and snapshots. `./scripts/check.sh` also validates individual selection, warning exit status, named suppression, suppression scope and isolation.
