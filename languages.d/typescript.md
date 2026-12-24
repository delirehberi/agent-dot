## Code size and structure

These limits apply to every TypeScript file, **including tests**. ESLint enforces them, so a change that breaks them fails `make lint` and CI.

| Rule | Limit |
|---|---|
| Lines per file (excluding blanks and comments) | 300 |
| Lines per function | 50 (not checked in test files) |
| Nesting depth (`if`/`for`/`try` inside each other) | 3 |
| Cyclomatic complexity per function | 10 |
| Parameters per function | 4 |

### Before you add code

- Check how long the file is first. If your change would take it past ~250 lines, split the file **before** adding the new code. Never append to a file that is already over the limit.
- Put new features in new files. Don't extend the biggest existing file because "that's where similar code lives".
- Before writing a helper, search for an existing one. Don't copy a function and change one line.

### How to split

- A large module becomes a folder: `feature/index.ts` re-exports `feature/<part>.ts`. Keep the public exports and import paths the same.
- Split by responsibility (queries, mapping, validation, handlers, UI sections), not by size into `part1.ts` and `part2.ts`.
- Routes: one file per sub-resource, plus a thin `index.ts` that mounts them.
- React: one component per file. Move data loading and mutations into `use<Thing>()` hooks and pure formatting into `utils.ts`.
- Tests: one spec file per feature, with shared fixtures and fakes in a `helpers/` folder next to the specs. No test file should hold a whole module's tests.

### Writing functions

- Use early returns and guard clauses instead of nested `if`/`else`.
- If a loop body or branch needs a comment to explain it, extract it into a named function.
- Replace long `if`/`switch` chains on a type or status with a lookup map or a handler per case.
- Pass an options object instead of a 5th positional parameter.

### Lint rules are not negotiable

- Never add `eslint-disable`, `// @ts-ignore` or `// @ts-expect-error` to get past a size, complexity or type rule. Fix the code.
- Never regenerate or add to `eslint-suppressions.json` (`--suppress-all`, `--suppress-rule`). That file may only shrink. After you fix a suppressed violation, prune it (`make lint-prune`).
- Never weaken lint, `tsconfig` or test settings to make a check pass.
- If a fix needs a bigger refactor than the task allows, stop and say so: leave a comment on the task describing what's needed. Don't work around the rule.

### Refactoring safely

- Keep refactors behaviour-preserving: no logic changes, no renamed public exports, no API or schema changes in the same change.
- Never delete or weaken tests while refactoring. The test count before and after must match.
- Make refactor commits separate from feature commits.

### Definition of done

A task is finished only when:

1. The check for this stage passes (see Verification Tiers in `AGENTS.md`). The full check covers lint, typecheck, build and test.
2. No file you touched is over the limits, and no new suppressions or disable comments were added.
3. Any file you touched that was already over the limit is no longer longer than it was. Leave code no worse than you found it.
