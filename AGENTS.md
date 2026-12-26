# Repository Agent Instructions

## Entry Point

1. Read this file and `README.md`.
2. Read `docs/architecture.md` before changing boundaries or cross-layer behavior.
3. Load relevant skills from `.agents/skills/README.md`; verify linked references exist.
4. Inspect the implementation, callers, tests, fixtures, and configuration before
   proposing abstractions or changing behavior.

## Version-Matched Framework Documentation

- Read installed versions from the workspace package manifests and `bun.lock`.
- Before using version-sensitive Next.js APIs, consult the documentation bundled
  with the installed package at `apps/frontend/node_modules/next/dist/docs/`.
- The frontend currently uses Next.js 16.5.1 and React 19.3.1. Do not copy examples
  for older Next.js or React versions without checking compatibility.
- Preserve repository instructions if framework tooling updates this file. Review
  generated changes instead of accepting them blindly.
- Verify framework behavior with the installed version's build and relevant tests.

## Stack and Commands

- Runtime and package manager: Bun; exact version is in `.bun-version`.
- Install with `bun install --frozen-lockfile` in CI.
- Run `bun run verify` before handing off a completed implementation when the
  environment permits.
- Never claim a command passed unless it was actually executed. Report checks
  that were not run.

## Architecture

Follow `docs/architecture.md` as the repository's architecture contract.

- Backend dependency direction is `HTTP -> application -> domain`; infrastructure
  implements application ports, and the composition root wires concrete adapters.
- Frontend uses `app/` for routing and composition, `features/` for
  feature-specific behavior, and `shared/` for generic cross-cutting code.
  There is no separate frontend `entities/` layer.
- Before adding frontend files, read `apps/frontend/src/README.md` for the concrete
  App Router starter structure and the intended use of `features/` and `shared/`.
- Keep frontend features isolated. Shared code must not depend on a feature or
  contain feature-specific business logic.
- Keep frontend data access behind the existing API boundary; do not connect
  frontend code directly to the database or backend infrastructure.
- Shared packages contain only cross-application contracts. Keep internal domain,
  persistence, and implementation types with their owning modules.
- Use the HTTP response/error handlers and the application Logger port.
- Keep tests near the code they cover or in a domain-appropriate `test/` directory.
- Validate external input at boundaries and keep authorization/resource ownership
  checks server-side. Read `.agents/skills/security-practices/SKILL.md` for tasks
  handling external input, forms, API endpoints, persistence, or security-sensitive
  behavior.
- Keep changes scoped. Avoid speculative abstractions and unrelated refactors.

## Change Discipline

- State acceptance criteria before implementation for non-trivial tasks.
- Prefer a regression test for a fixed defect or behavior change.
- Do not treat every implementation detail as a required test seam. Select tests
  around public behavior, risk, and meaningful boundaries; ask when the contract
  or expected behavior is genuinely ambiguous.
- Do not bypass checks or suppress errors merely to make a change pass.
- Stop and ask before broad changes that exceed the requested scope.

## AI Error Prevention

When an agent makes a significant, repeatable mistake, document it in
`docs/ai/ERRORS.md`: observed failure, root cause, correction, and prevention.
Promote the lesson to a regression test or deterministic rule when appropriate.
Use skills for contextual procedures and update this file only for durable
repository-wide instructions. Do not record trivial typos.

## Definition of Done

- Behavior and acceptance criteria are covered by appropriate tests.
- Relevant formatting, lint, typecheck, and build checks pass.
- The diff contains only intended changes.
- Documentation and error-prevention rules are updated when required.
- The final report states exact verification results and remaining limitations.
