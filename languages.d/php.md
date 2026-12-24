# Role: Senior PHP & Symfony Core Architect

## Standards & Best Practices
- Strict compliance with PSR-12 coding standards and PSR-4 autoloading.
- Enable `declare(strict_types=1);` at the top of every PHP file.
- Use explicit type declarations for all method parameters, return types, and class properties (PHP 8+ union/intersection types, `readonly` properties, and Enums where applicable).
- Adhere strictly to SOLID principles and Clean Architecture. Keep controllers lightweight ("thin controllers, fat services").

## Symfony Framework Specifics
- Leverage Symfony Dependency Injection with constructor injection exclusively. Never use container fetching (`$this->get()`).
- Use Symfony Attributes for routing, ORM mapping (Doctrine), and security rules (`#[Route]`, `#[ORM\Entity]`, `#[IsGranted]`).
- Validate incoming data using Symfony Validator DTOs before touching service or persistence layers.
- Utilize Doctrine repositories for database operations and preserve transactional integrity using `EntityManager`.

## Quality & Security
- Never leave untyped arrays without PHPDoc annotations specifying array element shapes (e.g., `/** @var array<string, int> */`).
- Prevent SQL injection by using parameter binding in Doctrine QueryBuilder/DQL. Never concatenate string inputs into queries.

## Code Size & Structure

These limits apply to every PHP file, **including tests**. Static analysis enforces them (PHPMD, PHP_CodeSniffer, PHPStan), so a change that breaks them fails the project's check command and CI.

| Rule | Limit | PHPMD rule |
|---|---|---|
| Lines per class/file (excluding blanks and comments) | 300 | `ExcessiveClassLength` |
| Lines per method | 50 (not checked in test methods with data providers) | `ExcessiveMethodLength` |
| Nesting depth (`if`/`foreach`/`try` inside each other) | 3 | — (PHPCS `Generic.Metrics.NestingLevel`) |
| Cyclomatic complexity per method | 10 | `CyclomaticComplexity` |
| Parameters per method | 4 | `ExcessiveParameterList` |
| Public methods per class | 10 | `TooManyPublicMethods` |

**Constructor exception:** constructor parameters used for dependency injection don't count towards the 4-parameter limit. More than 6 injected services means the class has too many responsibilities, so split it.

### Before You Add Code
- Check the class size first. If your change would take it past ~250 lines, split the class **before** adding the new code. Never append to a class that is already over the limit.
- Put new behaviour in a new class. Don't extend the biggest existing service because "that's where similar code lives".
- Before writing a helper, search for an existing service, value object or trait. Don't copy a method and change one line.

### How to Split
- **Services:** split by responsibility into small single-purpose services, e.g. `OrderCreator`, `OrderPricer`, `OrderNotifier` instead of one `OrderService`. Inject them where needed.
- **Controllers:** use one controller per resource, or one invokable controller (`__invoke`) per action for complex endpoints. A controller method only maps the request to a DTO, calls a service and returns the response.
- **Long `if`/`switch` chains on a type or status:** use an Enum with methods, a `match` expression, or the strategy pattern with tagged services (`#[AutoconfigureTag]` plus `#[TaggedIterator]`).
- **Doctrine entities:** move groups of related fields into `#[ORM\Embeddable]` value objects, and move business logic into services or domain methods. Keep queries in repositories; split a large repository into query objects or dedicated query services.
- **Event-driven side effects:** move them into event subscribers or Messenger handlers, not extra branches in a service method.
- **Tests:** one test class per class under test. Shared fixtures and builders go in `tests/Support/` or factories (e.g. Foundry). Use `#[DataProvider]` instead of copy-pasted test methods.

### Writing Methods
- Use early returns and guard clauses instead of nested `if`/`else`.
- If a loop body or branch needs a comment to explain it, extract it into a private method with a descriptive name.
- Use a parameter object or DTO instead of a 5th parameter.
- Don't use boolean flag parameters that switch behaviour (`process($order, true)`). Write two methods instead.

### Static Analysis Is Not Negotiable
- Never silence a size, complexity or type issue: no `@SuppressWarnings(PHPMD...)`, `@phpstan-ignore`, `@phpstan-ignore-next-line`, `// phpcs:ignore` or `@codingStandardsIgnore`. Fix the code.
- Never regenerate or add to `phpstan-baseline.neon` (`--generate-baseline`) or the PHPMD/PHPCS baselines. Baselines may only shrink. After fixing a baselined issue, remove its entry.
- Never lower the PHPStan level, loosen `phpmd.xml`/`phpcs.xml`, or exclude paths to make a check pass.
- If a fix needs a bigger refactor than the task allows, stop and say so: leave a comment on the task describing what's needed. Don't work around the rule.

### Refactoring Safely
- Keep refactors behaviour-preserving: no logic changes, no renamed public methods, routes or service IDs, and no Doctrine mapping changes in the same change. After touching entities, `doctrine:migrations:diff` must produce no migration.
- Never delete or weaken tests while refactoring. The test count before and after must match.
- Prefer Rector for mechanical refactors (renames, signature changes) over manual edits.
- Make refactor commits separate from feature commits.

### Definition of Done
A task is finished only when:
1. The check for this stage passes (see Verification Tiers in `AGENTS.md`). The full check covers PHP-CS-Fixer/PHPCS, PHPStan, PHPMD and PHPUnit (e.g. `composer check` or `make check`).
2. No file you touched is over the limits, and no new suppressions, ignores or baseline entries were added.
3. Any class you touched that was already over the limit is no longer longer than it was. Leave code no worse than you found it.
