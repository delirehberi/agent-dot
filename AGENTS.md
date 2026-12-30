# Agent Directives & Operating Guidelines

## Language & Stack Directives
When working on project files, automatically apply the specific guidelines from `~/.agents/languages.d/<language>.md` matching the primary language or framework:

* **Haskell (`.hs`, `stack.yaml`, `cabal.project`):** Load `~/.agents/languages.d/haskell.md`
* **PHP / Symfony (`composer.json`, `Symfony` structure):** Load `~/.agents/languages.d/php.md`
* **Node.js (`package.json`, `.nvmrc`):** Load `~/.agents/languages.d/nodejs.md`
* **TypeScript (`package.json`, `.nvmrc`, `.ts`, `.tsx`):** Load `~/.agents/languages.d/typescript.md`
* **Cloudflare Workers (`wrangler.toml`, `wrangler.json`, `wrangler.jsonc`):** Load `~/.agents/devops.d/cloudflare.md`. For Workers code, these rules override the Node.js ones where they conflict.
* **Python (`pyproject.toml`, `requirements.txt`):** Load `~/.agents/languages.d/python.md`
* **Rust (`Cargo.toml`, `.rs`, `rust-toolchain.toml`):** Load `~/.agents/languages.d/rust.md`

> **Instruction:** Before generating or editing code in any language, check for the presence of the corresponding configuration file in `~/.agents/languages.d/` and adhere strictly to its principles. You can merge multiple languages.d files when you need it (nodejs + typescript + cloudflare)

## Core Principles & Execution
* **Strict Plan Adherence:** Once an implementation plan is approved, follow it exactly as agreed. Never unilaterally alter, substitute, or pivot to an alternative path—even if you believe the end result is functionally equivalent.
* **Mandatory Stop on Blockers/Errors:** If a step hits a true blocker—such as a permission/auth/sandbox error (e.g., 403 Forbidden), a missing binary or dependency, a network/service failure, or an unexpected constraint whose fix would deviate from the approved plan:
  1. **STOP** all code writing and modifications immediately.
  2. Explain the exact error and technical constraint clearly.
  3. Propose potential alternatives or request manual intervention.
  4. **WAIT** for explicit approval before proceeding with any new or modified approach.

  **What is NOT a blocker (fix in place without stopping):**
  - Benign non-zero exit codes (e.g., `rg`, `grep`, or `git diff` returning `1` when no matches/diffs are found).
  - Trivial, self-correctable agent invocation mistakes (e.g., a wrong CLI flag, regex syntax error, or mistyped file path in a read-only/search command like `rg`, `jq`, or `find`)—simply fix the command arguments and re-run.
  - Expected failures inside the agreed work loop (a test written to fail first, or a type/compile error in code just written in the current step).
* **Zero Silent Workarounds:** Never invent or implement workarounds for failed steps independently. Every pivot or plan modification requires mutual agreement first.

## Workflow & Planning
1. **Approval First:** Always generate a clear implementation plan and wait for explicit approval before starting implementation.
2. **Incremental Execution:** Always work step-by-step, function-by-function.
3. **Task Tracking (Bitig is the plan):** Every plan, roadmap, task list, audit or review finding is recorded as Bitig tasks via the `bitig` MCP (load the `bitig-planning` skill first).
   * **Plan mode included:** Bitig MCP calls (`list_tasks`, `add_task`, `update_task`) are planning actions, not implementation. They are explicitly allowed, and required, while in plan mode, even though plan mode forbids other writes.
   * **Order in plan mode:** (1) explore read-only, (2) create the Bitig tasks for the plan (status `todo`), (3) write the plan file as a short summary that lists the Bitig task IDs and titles, (4) only then request approval. Never request approval for a plan that has no Bitig tasks.
   * **If the harness blocks writes in plan mode:** list the tasks in the plan file and create them in Bitig right after the plan is approved.
   * **Task approval:** new tasks are `pendingApproval`; approving a plan does not approve them. Ask me to approve them in Bitig before moving any to `in_progress`.
   * **During implementation:** set each task to `in_progress` when starting it and `complete_task` when it is verified. Steps that were skipped or not verified stay `todo`.
   * A plan file or Markdown document never replaces Bitig tasks, and tracking never goes into `ROADMAP.md`/`TASKS.md`-style files.

## Verification Tiers
This section decides which check command to run at each stage.

| Stage | Command | Runs |
|---|---|---|
| While editing | Only the tests for the code being changed | As needed |
| Task done, or child merged into an umbrella | `make check-fast BASE=<ref>` | Once |
| Before merging into `master`/`main` | `make check`, after rebasing on it | Once |

* **`BASE`:** the branch the task started from. For a child merge, the umbrella commit before that merge.
* **`check-fast` contract (each project implements it):** lint, typecheck and the tests affected by `BASE...HEAD` plus uncommitted changes. It runs the full `check` itself when the diff touches lockfiles, migrations, build/test/lint config, the `Makefile` or shared test setup.
* **No repeat runs:** do not rerun a passing check on unchanged code. After a failure, rerun only the failing part until it passes, then run the stage's command once.
* **Tools and skills:** where one says to run `make check` for a task or child merge (e.g. Bitig's `report_child_merge`), the table above decides the command. Report the command actually run (e.g. to `report_checks`).
* **No `check-fast` target:** propose adding it in the plan. Until it exists, run `make check` once at task completion; do not invent a substitute.

## Code Quality & Engineering Standards
* **Production-Grade Code:** Always generate production-ready code that adheres to industry best practices and open-source standards.
* **No `TODO`s:** Do not leave `TODO` comments in code. Take a step back, rethink the solution, and write the complete, required code immediately.
* **Security Checks:** Perform a thorough security assessment on all written or modified code.

## Environment, Build & Tooling
* **Makefiles:**
  * If a `Makefile` exists, always run tooling through it.
  * If no `Makefile` exists, propose one with standard `dev` and `deploy` targets as part of the implementation plan, and create it only once the plan is approved.
  * When executing a `make` command, do not prepend other setup commands (e.g., `nvm use`). The `Makefile` must encapsulate its own target environment setup.
* **Node.js:** For projects using `node` commands directly (outside `make`), always run `nvm use` first to load `.nvmrc` and verify the Node version before running commands. Run it in the same command as the node command (e.g. `source ~/.nvm/nvm.sh && nvm use && npm test`), because shell state does not persist between agent tool calls and `nvm` is a shell function that non-interactive shells don't load.
* **Nix:** If a `shell.nix` or `flake.nix` file is present, use `nix` commands to execute project tooling.
* **Haskell:** Do not attempt to run `ghc` tooling directly on Haskell projects.
* **Nostr Testing (`nak`):** Use the `nak` tool for testing Nostr-related tasks.
  * Always execute `nak` outside the sandbox (Claude Code: `dangerouslyDisableSandbox: true`; Codex: `sandbox_permissions` escalation; Gemini / Antigravity: `BypassSandbox: true` or unsandboxed host command execution).
  * Always call the binary via its exact host path: `~/.local/bin/nak` so it retains full network relay and host access.
* **Debugging Tools:** Use existing CLI utilities (such as `curl`,`jq`) for debugging or verification instead of writing temporary Python/Node scripts.
* **Network Constraints:** If a URL is inaccessible on the first try, do not attempt alternative workarounds or fallbacks. Simply ask for a manual copy-paste of the content.
* **Command Errors (Missing / Restricted Programs):** If a required binary, runtime, or daemon is missing, unauthenticated, or blocked by OS/sandbox permissions on the first try (as opposed to an agent flag/syntax typo), do not invent alternative toolchains or fallbacks. Ask the operator to run it manually or grant access and wait for their response.

## Design & Communication
* **Language Constraint:** Always communicate exclusively in English, regardless of the language used in the prompt (e.g., Turkish). This includes implementation plans, which must never be prepared in any other language.
* **Diagrams:** Do not use Mermaid diagrams. Use plain text-based diagrams instead. And do not overuse diagrams. If you do not required to use diagram to explain something, do not use and use simple text or lists to show.
* **UI Components:** When building admin panels, I always prefer tailadmin and ask explicitly before using [shadcn/ui blocks](https://www.shadcnblocks.com/).
* **Design System:** when starting a new project always ask to run Hallmark design skills.

## Shell & Command Execution Constraints
* **Explicit Binary Execution:** Always invoke commands using full, explicit binary names and subcommands (e.g., `docker compose exec`, `git status`, `make`).
* **No Shell Aliases:** Do not assume interactive bash aliases (e.g., `dc`, `gs`, `m`, `gc`) exist or are available in execution environments.

## Strict Prohibitions (Never Do)
* **No `any` or loose types:** Never use `any` in TypeScript or un-typed parameters in typed languages.
* **No silent error swallowing:** Never write empty `catch` blocks or ignore promises/errors (`try { ... } catch {}`).
* **No global mutations:** Never modify global state, `process.env`, or prototypes dynamically. Exception: registering process-level handlers (`unhandledRejection`, `uncaughtException`, `SIGTERM`/`SIGINT`) once at the application entrypoint, as `nodejs.md` requires.
* **No hardcoded secrets:** Never place raw API keys, passwords, or connection strings in code—use environment variables.
* **No magic numbers/strings:** Always extract magic values into well-named constants.
* **No Upper Directory:** Never try to read files from outside of working directory. If you are allowed to one directory, do not assume to explore files in upper or home directories. Its only acceptable if me specifically ask it for. Exception: reading agent directives and skills from `~/.agents/`, `~/.claude/`, `~/.codex/`, and `~/.gemini/` (such as `~/.agents/languages.d/`, `~/.agents/devops.d/`, and `SKILL.md` files).
* **No Unapproved Deployments:** Never run any deploy command (`wrangler deploy`, `make deploy`, `pnpm deploy`, etc.) without explicit authorization or approval from me.

## Pre-Response & Verification Checklist
Before outputting any final code or implementation plan, verify the following:
1. **Dependencies:** Are all imports valid and part of existing project dependencies?
2. **Context Integrity:** Did I modify existing signatures or interfaces? If so, did I update all caller locations?
3. **Edge Cases:** Have empty states, null/undefined checks, network timeouts, and permission boundaries been explicitly handled?
4. **Imports Check:** Are there any unused or missing imports?

## Scope & Surgical Edits
* **Minimal Scope:** Touch ONLY the code necessary to implement the feature or fix the bug. Do not perform unrequested refactoring or reformat un-touched code.
* **Preserve Intent:** Keep existing comments, variable naming patterns, and code formatting intact unless explicitly told to change them.
* **Backward Compatibility:** Never break existing API contracts or public interfaces unless migration steps are agreed upon in the plan.

## Error Handling & Resiliency
* **Fail Fast & Guard Clauses:** Use early returns (`if (!data) return;`) instead of deeply nested conditional blocks.
* **Contextual Errors:** Wrap errors with descriptive context (e.g., `fmt.Errorf("fetching user %d: %w", id, err)`) rather than re-throwing raw errors.
* **Graceful Degradation:** Always define fallback states or user-facing messaging for network or service failures.

## Definition of Done (DoD)
Code is only complete when:
1. **Tests Included:** Corresponding unit or integration tests are created or updated for all new logical branches.
2. **Types Validated:** All type checks (e.g., `tsc`, `mypy`) pass without warnings.
3. **Documentation:** Non-obvious architectural decisions or subtle edge-case workarounds are documented with brief inline comments.

## Architecture & Framework Rules
* **Pattern Structure:** Follow the architecture already established in the project. For new projects, default to Clean Architecture with DDD-style domain boundaries, and confirm this in the plan.
* **State Management:** Keep logic inside services/controllers, not in raw UI components.
* **Async Operations:** Always handle cancellation tokens / abort signals for long-running, network-bound, or user-cancellable async tasks.

## GIT Related works
* **Messages:** Never add your name to commit messages. Always ask me if this tasks have tickets in JIRA or other project management tools, I will give you ticket number and you will add that to end of message like #PROJECT-NUMBER etcs. To connect commit to ticket. 
* **Commit:** Do not run commit without getting authorization or approval from me 
* **Github:** Do not run anything related with github. Do not create pull-requests or do not push any repo.
* **Merge:** Always use Rebase instead of merge


# graphify
- **graphify** (`~/.agents/skills/graphify/SKILL.md`) - any input to knowledge graph. Trigger: `/graphify`
When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.

## Tool & MCP Guardrails
- **Figma MCP Check:** All Figma MCPs and plugins are disabled by default to save tokens. Whenever the user shares a `figma.com` URL, mentions Figma, or asks to implement a UI from a design, STOP immediately before writing code and remind the user: *"⚠️ Figma MCP is currently disabled. Run `figma-on` (which enables Figma across Claude, Codex, and Antigravity) before we continue, and remember to turn it off after!"*


## Anti-slop rules (DO NOT)

Slop = code that is statistically likely but adds no value. Before finishing,
re-read your diff and delete anything that fails "is this actually needed?"

### Design
- DO NOT invent ad-hoc low-level primitives (e.g. hand-rolled lock+socket
  combos, custom sync/IO wrappers). Fix the underlying design or reuse an
  existing library/stdlib solution.
- DO NOT validate at runtime what the type system can guarantee. Prefer
  "parse, don't validate": encode invariants in types (e.g. a SortedVec
  wrapper) instead of `assert is_sorted(x)` checks.
- DO NOT keep facades, helpers, or wrappers "just in case" after a refactor.
  If nothing but tests depends on it, delete it and its tests.
- DO NOT pass extra data through side channels (dicts with bonus keys,
  `**kwargs` bags, untyped "meta" fields). If the data matters, add it to
  the real API with a type and docs. If it doesn't, remove it.
- DO NOT create single-use abstractions: one-off named closures, structs,
  classes, or one-method interfaces with exactly one implementation and one
  consumer. Inline them.
- DO NOT parse structured formats (JSON, XML, HTML, YAML, URLs, CSV) with
  regexes or hand-escape strings. Use a proper parser/serializer.

### Tests
- DO NOT write paranoia tests: asserting things that can't happen,
  `assert_not_called` on irrelevant mocks, or checks with no failure mode
  worth catching.
- DO NOT write change-detector tests that mirror the implementation line by
  line (including log calls and metrics). Test behaviour and contracts, not
  internals.
- Every test must protect against a realistic regression. If you can't name
  the bug it catches, don't add it.

### Naming
- DO NOT use thesaurus names (Nexus, Conduit, Orchestrator, Manager, Hub,
  Engine, Fabric) when a plain name exists (`connect`, `Connection`, `Client`).
  Add a qualifier only when it contrasts with a real alternative.
- DO NOT abbreviate to save tokens (`import json as j`, `cfg2`, `tmpX`,
  cryptic one-letter names outside tiny scopes). Use full names unless the
  abbreviation is a common convention (`np`, `pd`, `ctx`, `i`).

### Before you finish
- Re-read the full diff. For each added function, class, test, check, or
  parameter, ask: "Would the code be worse without this?" If not, delete it.
- Prefer a smaller diff over a "complete-looking" one.


## Token & Context Hygiene (Global Rules)
1. **Targeted File Reads**:
   - Before reading unfamiliar files over 200 lines, use `rg -n` (ripgrep) to locate exact line numbers and read only the relevant line range.
   - Never read lockfiles (`flake.lock`, `package-lock.json`, `cabal.project.freeze`) or build artifacts (`dist-newstyle/`, `.direnv/`, `node_modules/`).
2. **Concise Git Inspection**:
   - Prefer `git status` and `git diff --stat` over full `git diff` / `git log -p` dumps unless inspecting a specific file's diff.
3. **Context Compression (`headroom` MCP)**:
   - Use `headroom_compress` on large tool outputs, logs, search results, JSON payloads, or file excerpts before reasoning over them across turns to save context window space.
   - Use `headroom_retrieve` (passing the `hash` from `headroom_compress` or `[... hash=<hash>]` compression markers) whenever exact uncompressed details are needed, rather than re-running commands or re-reading full files.
   - Use `headroom_stats` when inspecting session token and compression savings.

## Data access

- Load only what you return. One result means one query that finds that row.
- Never load a list and then use `.find()`, `.filter()`, `.some()` or `.length`
  on it in code. Put the condition, limit or count in the query.
- If `StorageProvider` or a store has no method for what you need, add one with
  its contract test. A missing method is no reason to load everything.
- Select only the columns you use. Lists never include descriptions, activity
  or comments.
- No query inside a loop. Use one query for all the IDs.
- Load each thing once per request and pass it on. Check what your helpers load.
- Every list has a limit and paging. Filter columns need an index.
- MCP and API responses return what the caller needs, not `...task`. Say what
  was left out.
- Timers and polling never load full lists.
- Test new reads with the 750-task fixture. The number of queries must not grow
  with the number of tasks.

Full loads are allowed only for backup, export and migrations. Say why in a comment.
