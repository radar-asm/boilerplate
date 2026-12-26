# Skills Index

Skills are task-specific operating procedures. Load only the skills relevant to the
current task. Repository architecture and conventions are defined in
`docs/architecture.md`; skills explain how to work within those conventions.

## General engineering

- `codebase-first-pragmatic-dev`: inspect first, keep changes scoped, preserve contracts.
- `code-structure`: responsibilities, cohesion, and avoiding premature abstractions.
- `naming-conventions`: names for symbols, files, directories, components, and APIs.
- `debugging`: evidence-based root-cause investigation.
- `tdd`: red-green-refactor workflow for behavior changes when appropriate.
- `testing-best-practices`: test design, coverage, isolation, and useful assertions.
- `adversarial-quality-workflow`: feature delivery with functional tests, adversarial audit, reproducible findings, fixes, and final verification.
- `typescript`: TypeScript type safety and project conventions.
- `security-practices`: trust boundaries and security-sensitive changes.
- `adr-skill`: recording significant architectural decisions.
- `git-merge-conflicts`: resolving merge conflicts.

## Frontend

- `react-patterns`: React 19 patterns and the repository's Next.js App Router boundaries.
- `vercel-react-best-practices`: performance guidance for React and Next.js.
- `vercel-composition-patterns`: composable React component APIs.
- `web-design-guidelines`: interface quality and accessibility review.
- `design-variants`: exploring UI alternatives within established product constraints.

## Backend and infrastructure

- `drizzle-orm`: database schemas, queries, migrations, and RLS.
- `sql`: SQL design and query review.
- `docker-best-practices`: container builds and runtime configuration.
- `devops-engineer`: deployment, CI/CD, and operations.

A skill may link to supporting references inside its own directory. Verify that a
referenced file exists before relying on it. Skills do not override repository
architecture, installed dependency versions, or explicit task scope.
