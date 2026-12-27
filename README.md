# Boilerplate

TypeScript monorepo starter with a Bun workspace, a Next.js App Router frontend,
and an API application.

## Requirements

- Bun version from `.bun-version`.
- Dependencies installed from the committed `bun.lock`.

## Getting started

```bash
bun install
bun run --filter @boilerplate/frontend dev
```

Open [http://localhost:3000](http://localhost:3000).

The frontend starter includes:

- Next.js App Router with a root layout.
- Home route (`/`) and example route (`/about`).
- Shared navigation using `next/link`.
- Global styles, metadata, and a 404 page.
- TypeScript path alias `@/*` mapped to `src/*`.

## Frontend structure

See [apps/frontend/src/README.md](apps/frontend/src/README.md) for the route
layout and guidance on when to introduce `features/` and `shared/`.

## Repository standards

- [Architecture and engineering standards](docs/architecture.md)
- [Agent instructions](AGENTS.md)
- [Skills index](.agents/skills/README.md)

The architecture document describes intended boundaries. ESLint enforces
selected security and dependency constraints; it is not intended to dictate
every implementation detail.

## Useful commands

```bash
bun run --filter @boilerplate/frontend dev
bun run --filter @boilerplate/frontend build
bun run --filter @boilerplate/frontend typecheck
bun run lint
bun run test
bun run verify
```
