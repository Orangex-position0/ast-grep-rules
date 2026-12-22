# Changelog

## Unreleased

### Rust 安全规则

- 新增 8 条 opt-in warning：SQLx 空密码/硬编码密码、postgres 空密码、tokio-postgres 空密码/硬编码密码、reqwest 禁用 TLS 校验/硬编码认证、OpenSSL 禁用校验。
- 迁入上游正反例，补现代 OpenSSL、环境变量和安全配置测试、快照及业务接入验证；不含自动修复。
- 记录 ast-grep-essentials 来源、ID 映射及 Apache-2.0 许可，详见 THIRD_PARTY_NOTICES.md。

### Added

- 新增 `java-review-unused-local-variable`，按需复核同一块内后续没有同名引用的单变量局部声明。提供正反例、匹配快照和业务接入检查，无自动修复。
- `java-no-empty-catch`：error，检查空 catch 和仅含注释的块。
- `rust-no-tokio-unbounded-channel`：warning，检查全路径和常见 mpsc 无界 channel 调用；直接导入、别名及同名模块存在已记录的覆盖限制。
- 对应规则测试、匹配快照、业务配置与抑制范围检查，以及固定 ast-grep 0.51.3 的 CI。
- 验证脚本新增规则 ID、测试对应关系及正反例完整性检查，固定元信息格式见中英文 README。
- 第二批新增 5 条 warning 规则：`java-no-catch-throwable`、`rust-no-blocking-sleep-in-async`、`rust-review-detached-spawn`、`java-review-unbounded-executor`、`java-review-jackson-default-typing`。均无自动修复，适用边界及已知误报、漏报见 README。
- 新规则配套正反例、边界测试及快照，验证脚本新增逐条选择、warning 退出码、抑制隔离和 Throwable/空 catch 重叠检查。
- 新增 `java-no-weak-cipher`：显式启用的 error 门禁，限定 API 来源和字面量变换字符串；提供兼容豁免、已知覆盖限制、测试快照及选择/抑制/退出码验证。
- 新增 `java-no-return-in-finally` error 门禁：排除嵌套执行作用域，包含 32 个用例、匹配快照及选择/抑制隔离/退出码验证；不检查 throw，不自动修复。
- 新增 `java-no-empty-control-body` error 门禁：检查 if/else 与各类循环的分号空体，排除空块和语法分隔符；含 41 个用例、快照及选择/抑制隔离/退出码验证，不自动修复。
- 新增 `java-no-transactional-private-method` error 门禁：仅在项目确认 Spring proxy 模式和 bean 范围后启用，限定注解来源；包含 43 个用例、快照及选择/抑制隔离/退出码验证，不自动修复。
- 新增 `java-no-service-to-controller-import` error 门禁：按项目采纳的完整小写 service/controller 包段约定检查普通、通配符及静态导入，含 DTO/VO；提供 51 个用例、快照及选择/抑制隔离/退出码验证，披露第三方同名包和类型解析限制，不自动修复。
- 新增 `java-no-controller-to-mapper-import` error 门禁：按项目采纳的完整小写 controller/mapper 包段约定检查普通、通配符及静态导入，涵盖 Mapper 接口、DTO 和辅助类；提供 51 个用例、快照及选择/抑制隔离/退出码验证，披露第三方同名包和类型歧义限制，不自动修复。
- 新增 `java-no-mapper-to-service-import` error 门禁：项目确认 Mapper 职责及依赖方向后，按完整小写 mapper/service 包段检查普通、通配符及静态导入，涵盖 Service 接口、DTO 和辅助类；提供 51 个用例、快照及选择/抑制隔离/退出码验证，披露第三方同名包和类型歧义限制，不自动修复。
- 新增 `java-no-domain-spring-import` error 门禁及 `rules/java/ddd/` 分类：项目要求 Domain 与 Spring 完全解耦后按需启用，检查 domain 包对精确 org.springframework 前缀的普通、通配符及静态导入，包含注解；提供 60 个用例、快照及选择/抑制隔离/退出码验证，不检查其他框架，不自动修复。
