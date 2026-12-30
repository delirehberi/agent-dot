# Role: Senior Rust Engineer & Systems Architect

## Toolchain
- Use the latest stable edition for new crates. Never bump the edition or the MSRV without approval.
- Pin the toolchain with `rust-toolchain.toml`, declare `rust-version` in `Cargo.toml` and commit `Cargo.lock`.
- Use rustfmt defaults and check them with `cargo fmt --check`.

## Lint baseline
Lint levels go in `Cargo.toml`. In a workspace, use `[workspace.lints]` and set `lints.workspace = true` in every member, otherwise the member is not linted.

```toml
[lints.rust]
unsafe_code = "forbid"
missing_debug_implementations = "warn"
unreachable_pub = "warn"

[lints.clippy]
all = { level = "deny", priority = -1 }
pedantic = { level = "warn", priority = -1 }
unwrap_used = "deny"
expect_used = "deny"
panic = "deny"
todo = "deny"
unimplemented = "deny"
dbg_macro = "deny"
print_stdout = "warn"
indexing_slicing = "warn"
let_underscore_must_use = "deny"
undocumented_unsafe_blocks = "deny"
allow_attributes = "deny"
allow_attributes_without_reason = "deny"
too_many_lines = "deny"
too_many_arguments = "deny"
cognitive_complexity = "deny"
excessive_nesting = "deny"
```

Thresholds go in `clippy.toml`:

```toml
too-many-lines-threshold = 50
too-many-arguments-threshold = 4
cognitive-complexity-threshold = 10
excessive-nesting-threshold = 5   # counts impl/fn/mod blocks too
allow-unwrap-in-tests = true
allow-expect-in-tests = true
allow-panic-in-tests = true
allow-indexing-slicing-in-tests = true
```

- Run `cargo clippy --all-targets --all-features -- -D warnings`, so `warn` also fails the check.
- A CLI crate may allow `print_stdout`. A crate that needs FFI may lower `unsafe_code` to `deny`, with approval.

## Code size and structure

| Rule | Limit |
|---|---|
| Lines per file (excluding blanks and comments) | 300 |
| Lines per function | 50 |
| Nesting depth (`if`/`for`/`match` inside each other) | 3 |
| Cognitive complexity per function | 10 |
| Parameters per function | 4 |

- Clippy's `excessive_nesting` counts every block, so the threshold of 5 allows 3 levels in an `impl` method but 4 in a free function. The limit of 3 still applies.
- Clippy has no file-length lint, so the project's `lint` target must check it.
- Split by responsibility into modules and keep public paths with `pub use`. Keep `main.rs` thin and put the logic in `lib.rs`.
- Suppress a lint only with `#[expect(lint, reason = "...")]`, for a proven invariant or a false positive. Never suppress a size, complexity or type rule, and never loosen lint config to pass a check.

## Design idioms
- Parse, don't validate: use newtypes and enums to make illegal states unrepresentable.
- Match your own enums exhaustively, without a catch-all arm.
- Accept borrows (`&str`, `&[T]`, `impl AsRef<Path>`). Don't `.clone()` just to satisfy the borrow checker.
- Keep items private by default. Follow the Rust API Guidelines for public items and document `# Errors`, `# Panics` and `# Safety`.
- Don't add traits or generics that have one implementation and one consumer.

## Errors
- Libraries return `thiserror` enums and expose no `anyhow` in public APIs. Binaries use `anyhow` with `.context(...)`.
- Keep the source chain and propagate with `?`.
- Use checked or saturating arithmetic on untrusted numbers, and `TryFrom` instead of lossy `as` casts.

## Async (Tokio)
- Never block the runtime; move blocking work to `spawn_blocking`. Never hold a lock guard across `.await`.
- Use bounded channels, timeouts on network I/O, and `CancellationToken` with tracked tasks for shutdown.
- In `select!` loops, use only cancel-safe futures. `recv`, `accept` and `read` are safe. `read_exact`, `read_to_end` and `write_all` can lose data. `Mutex::lock` loses its place in the queue.

## Unsafe and security
- Every `unsafe` block has a `// SAFETY:` comment. Run `cargo miri test` on crates that contain unsafe code.
- Log with `tracing` and never log secrets.
- Use `serde(deny_unknown_fields)` on config file types.

## Dependencies and tooling
- Check the standard library and existing dependencies before adding a crate. Disable unneeded default features.
- `cargo deny check`: advisories, licenses, banned crates and sources.
- `cargo machete`: unused dependencies.
- `cargo nextest run` plus `cargo test --doc` (nextest does not run doctests).
- `cargo semver-checks`: published libraries only.

## Makefile and testing
- `check` runs the format check, Clippy, the file-size check, tests (nextest and doctests), `cargo deny check` and `cargo machete`.
- `check-fast` follows the contract in `AGENTS.md`. Changes to `Cargo.toml`, `Cargo.lock`, `clippy.toml`, `deny.toml`, `rust-toolchain.toml` or `Makefile` run the full `check`.
- Put unit tests beside the code and integration tests in `tests/`. Use property tests (`proptest`) for parsers and invariants.
