# Third-party notices

## ast-grep-essentials Rust security rules

The eight rules in `rules/rust/security/` and their corresponding tests and
snapshots are adapted from https://github.com/coderabbitai/ast-grep-essentials,
commit `7312010`. The upstream LICENSE is Apache License 2.0, retained in
`LICENSES/ast-grep-essentials-Apache-2.0.txt`. Its package.json instead declares
ISC; this inconsistency is recorded here rather than silently relicensing
upstream material. No upstream NOTICE file was present at this revision.
These adapted files are not covered solely by this repository's MIT license.

Modifications: stable Rust-prefixed IDs, Chinese diagnostic text, normalized
utility identifiers for ast-grep 0.51.3, removal of upstream custom metadata,
additional safe/boundary fixtures, regenerated snapshots, and support for modern
OpenSSL SslVerifyMode::NONE (qualified, directly imported and aliased forms).

| Upstream ID | Local ID |
| --- | --- |
| `empty-password-rust` | `rust-sqlx-no-empty-password` |
| `hardcoded-password-rust` | `rust-sqlx-no-hardcoded-password` |
| `postgres-empty-password-rust` | `rust-postgres-no-empty-password` |
| `reqwest-accept-invalid-rust` | `rust-reqwest-no-invalid-tls` |
| `secrets-reqwest-hardcoded-auth-rust` | `rust-reqwest-no-hardcoded-auth` |
| `ssl-verify-none-rust` | `rust-openssl-no-disabled-verification` |
| `tokio-postgres-empty-password-rust` | `rust-tokio-postgres-no-empty-password` |
| `tokio-postgres-hardcoded-password-rust` | `rust-tokio-postgres-no-hardcoded-password` |
