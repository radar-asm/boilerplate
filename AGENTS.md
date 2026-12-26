# Repository Agent Instructions

## Entry Point

1. Read this file and `README.md`.
2. Read `docs/architecture.md` before changing boundaries or cross-layer behavior.
3. Find the relevant skill in `skills/README.md` and read its `SKILL.md` plus
   references required by the task.
4. Inspect existing implementation and tests before proposing abstractions.

## Version-Matched Framework Documentation

- Before changing frontend framework code, read the installed versions from
  `apps/frontend/package.json`; do not assume APIs from a newer release.
- For Next.js, consult the documentation bundled with the installed package at
  `apps/frontend/node_modules/next/dist/docs/` before relying on remembered
  APIs or examples from another version.
- Next.js 16.5+ may manage framework-specific agent instructions in this file.
  Preserve repository instructions and review any generated changes rather than
  blindly accepting them.
- Verify framework behavior with the installed version's build, lint, and tests.

## Stack & Commands

- Runtime and package manager: Bun; exact version is in `.bun-version`.
- Install with `bun install --frozen-lockfile` in CI.
- Run `bun run verify` before handing off a change.
- Never claim a command passed unless it was actually executed; report commands and
  results, including checks not run.

## Architecture

- Keep frontend, API, and shared package boundaries enforced by ESLint.
- Follow `HTTP -> application -> domain`; infrastructure implements application
  ports, and the composition root wires concrete adapters.
- Shared packages contain only cross-application contracts. Keep internal domain,
  persistence, and implementation types with their owning modules.
- Use the HTTP response/error handlers and the application Logger port; do not
  construct response envelopes or write console output in individual routes.
- Keep unit tests independent of HTTP transport; test routes, request logging, and
  response serialization under `apps/api/test/integration`.
- Keep domain errors in `domain/shared` or feature-local modules, application errors
  in `application/errors`, and translate application errors to HTTP only at the
  transport boundary.
- Do not compare values directly to string literals; define named constants for
  finite vocabularies. A `typeof` type guard is allowed.
- Follow dependency direction documented in `docs/architecture.md`.
- Validate external input at boundaries; do not read process environment outside the
  validated environment module.
- Bound all untrusted input explicitly: every string and number needs domain-appropriate
  length/range limits; arrays, nested structures, files, batches, pagination, and HTTP
  request bodies need size/count limits. Frontend validation is UX only; enforce limits
  again in the backend and, for persisted data, with database constraints. Read
  `.agents/skills/security-practices/SKILL.md` for every task handling external input,
  forms, API endpoints, persistence, or security-sensitive behavior.
- Keep changes scoped. Avoid speculative abstractions and unrelated refactors.

## Frontend organization

- Keep the Next.js App Router in `apps/frontend/src/app`; route files compose features and remain thin. Put reusable business/UI code in `src/features/<feature>` or `src/shared`.
- Organize feature-owned code by responsibility. Create folders only when needed: `components/`, `hooks/`, `providers/`, `api/`, `queries/`, `schemas/`, `types/`, and `utils/`.
- Custom hooks belong in the owning feature's `hooks/`; cross-feature hooks belong in `shared/hooks/`. Context providers belong in the owning feature's `providers/`; application-wide providers belong in `src/app/providers/`.
- Keep HTTP request/response functions in `api/` and keep them independent of React. Put TanStack Query options and React query/mutation hooks in `queries/`. Do not fetch from components with ad hoc Effects. Prefer Server Components for server-side data access and keep client boundaries small.
- Tests and specs must live only in the owning `test/` directory: `apps/frontend/test/`, `apps/api/test/`, `packages/<package>/test/`, or `scripts/test/`. Use `.test.*` or `.spec.*` names. Never put tests in `src/` or beside production modules.
- Test fixtures and mocks belong under the corresponding `test/fixtures/` (or `test/mocks/`) directory. Never put fixture or mock files/directories in production source.
- A feature may expose a deliberate public API through `src/features/<feature>/index.ts`. Routes and other features import public exports through that entrypoint; implementation details remain private. Use explicit named re-exports. Do not create empty barrels or giant catch-all barrels, and do not use a barrel to bypass dependency direction. Internal modules within one feature may import each other directly.
- Do not add folders or barrels before they have a real consumer. Keep the folder tree shallow enough to navigate, but do not flatten distinct responsibilities.

## Change Discipline

- State acceptance criteria before implementation for non-trivial tasks.
- Prefer a regression test for every fixed defect.
- For mechanically detectable constraints, add a deterministic rule and a negative
  fixture proving it rejects the violation.
- Do not bypass lint, type checks, tests, hooks, or CI to make a change pass.
- Stop and ask before broad changes that exceed the requested scope.

## AI Error Prevention

When an agent makes a significant, repeatable mistake, document it in
`docs/ai/ERRORS.md`: observed failure, root cause, correction, and prevention.
Promote the lesson to a regression test or deterministic rule whenever possible;
use a skill for contextual procedures and update this file only for durable
repository-wide instructions. Do not record trivial typos.

## Definition of Done

- Behavior and acceptance criteria are covered by tests.
- Formatting, lint, typecheck, and tests pass.
- The diff contains only intended changes.
- Documentation and error-prevention rules are updated when the change requires them.
- Final report states exact verification results and remaining limitations.

## Completion gate

Run `bun run verify` before reporting an implementation complete. Do not bypass
formatting, lint, type checks, tests, or repository architecture policies.
