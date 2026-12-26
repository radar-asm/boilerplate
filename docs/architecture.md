# Architecture and Engineering Standards

This document is the repository's normative architecture contract. Skills provide
task-specific procedures and examples; they must remain consistent with this
document. Tooling may automate selected checks, but an automated rule is not a
reason to preserve a convention that conflicts with this architecture.

## Workspace boundaries

This repository is a Bun-managed TypeScript monorepo:

- `apps/api`: HTTP transport, application use cases, domain rules, infrastructure,
  and validated runtime configuration.
- `apps/frontend`: Next.js App Router application.
- `packages/shared`: contracts intentionally consumed by both the API and frontend.
- `scripts`: repository tooling and executable policies.

A type belongs in `packages/shared` only when it crosses an application boundary.
Persistence records, domain entities, repository models, and internal function
types stay with their owner. Do not turn shared packages into dumping grounds.

## Backend architecture

The API uses feature-oriented modules with explicit Clean Architecture boundaries:

```text
apps/api/
  application/
    errors/
    <feature>/
    ports/
  domain/
    <feature>/
    shared/
  http/
    <feature>/
    error-handler.ts
    request-logger.ts
    response-handler.ts
    router.ts
  infra/
    db/
    logger.ts
  shared/
    constants/
  env.ts
  index.ts
```

### Responsibilities and dependency direction

- **HTTP** owns routes, controllers, request parsing, HTTP status codes, and
  serialization. It translates transport input into application calls and
  application results into HTTP responses.
- **Application** owns use cases, orchestration, application-level errors, and
  ports required by use cases. It coordinates domain behavior without depending
  on HTTP transport or concrete infrastructure.
- **Domain** owns business rules, entities, value objects, and domain errors.
  It must not depend on outer layers, database libraries, or runtime APIs.
- **Infrastructure** implements application ports and contains I/O adapters:
  database repositories, external API clients, queues, and logging transports.
- **Composition root** (`apps/api/index.ts`) wires concrete infrastructure,
  application services, HTTP routes, and validated configuration.

```text
HTTP ───────> Application ───────> Domain
                  ^                  ^
                  |                  |
Infrastructure ───┘──────────────────┘

Composition root wires concrete implementations.
```

HTTP calls application use cases rather than importing domain services directly.
Infrastructure implements ports declared by application. Domain is the innermost
layer and has no dependency on outer layers.

Keep feature-specific code with its owning feature. Avoid global
`constants.ts`, `types.ts`, or `errors.ts` dumping grounds. Keep concepts close
to the module that owns their meaning.

## Frontend architecture

The frontend uses a deliberately small `features + shared` structure. It does
not adopt full Feature-Sliced Design and does not introduce a separate
`entities` layer.

```text
apps/frontend/src/
  app/
    <route>/
      page.tsx
      layout.tsx
  features/
    <feature>/
      components/
      hooks/
      contexts/
      providers/
      services/
      types/
      utils/
      index.ts (only when a deliberate public entry point is useful)
  shared/
    components/
      ui/
    hooks/
    contexts/
    providers/
    lib/
    types/
    utils/
```

Create only the directories a feature actually needs. This tree describes
available organizational options, not a requirement to create empty folders.

### Responsibilities

- **`app/`** owns Next.js routing files, layouts, route metadata, loading and
  error boundaries, and composition of feature-level UI. Keep route files thin;
  move substantial behavior and feature UI into the owning feature.
- **`features/<feature>/`** owns feature-specific components, hooks, context,
  providers, services, types, and utilities. A feature should be understandable
  without navigating through unrelated feature folders.
- **Feature isolation** is the default: do not import implementation details from
  another feature. If two features genuinely need the same capability, first
  determine whether it is a generic shared capability or whether the domain
  boundary is wrong. Do not create cross-feature dependency graphs by default.
- **`shared/`** owns generic UI primitives and cross-cutting, domain-neutral
  utilities, hooks, contexts, providers, and libraries. It must not contain
  feature-specific business logic or depend on a feature.
- **Hooks** live in a feature's `hooks/` directory or in `shared/hooks/` when
  genuinely cross-cutting. Do not put custom hooks in `components/`.
- **Contexts** are declared in `contexts/`; provider components live in
  `providers/`. A small feature may keep a trivial context/provider together
  until separation improves clarity.
- **UI primitives** belong in `shared/components/ui/`. Components that express
  business concepts or feature behavior stay inside their feature.
- **Server Components** are the default. Add `"use client"` only at the smallest
  boundary that needs browser APIs, state, effects, or event handlers.
- **Data access** follows the existing API boundary. Frontend Server Components
  and Server Actions may call server-side API/service modules, but must not
  connect directly to the database or import backend infrastructure.
- **Barrel files** are optional. Do not add `index.ts` files mechanically; use
  direct imports unless a deliberate public entry point improves the module API.

Do not create a new architectural layer, global registry, or shared abstraction
without a concrete use case. Prefer a clear feature-local implementation over
premature generalization.

## Shared API contracts

`packages/shared` is the source of truth for data crossing the API boundary:

- Zod schemas for shared request and response payloads.
- DTOs and response types inferred from those schemas.
- API error-code vocabulary and standard problem-details contracts.

The frontend consumes these contracts instead of redeclaring backend response
shapes. The API validates incoming external data at the transport boundary.
Internal domain types are not exported merely to avoid writing a separate DTO.
`apps/api/shared` is reserved for backend-only cross-cutting primitives; it is
not a second contract package.

## Naming conventions

Naming should communicate meaning from the perspective of the caller or consumer.
Use `.agents/skills/naming-conventions/SKILL.md` as the detailed naming guide.

- Functions use a meaningful verb + noun in camelCase.
- Boolean names communicate predicates with prefixes such as `is`, `has`,
  `can`, or `should`.
- Variables use descriptive nouns; collections are plural and iteration values
  are singular. Short names are acceptable for small, local scopes.
- Constants use `UPPER_SNAKE_CASE` only for genuinely fixed configuration or
  finite vocabularies; ordinary values remain camelCase.
- React components use PascalCase. Event props use `on<Event>`; internal event
  handlers use `handle<Event>`. Custom hooks use `use<Name>` only when they
  actually follow the Hooks rules.
- Project-authored source files and directories use kebab-case; framework-required names such as `page.tsx` and `layout.tsx` are exceptions. Prefer descriptive filenames over
  generic names such as `utils.ts`, `helpers.ts`, or indiscriminate
  `index.ts` files.
- REST resources use plural kebab-case nouns. HTTP methods express CRUD actions;
  non-CRUD operations use an explicit action subresource. Keep route nesting
  shallow and use one casing convention consistently per API.

These conventions guide code review. Do not try to enforce semantic naming quality
with brittle regular expressions; automated checks should target only patterns
that can be verified reliably.

## HTTP response conventions

### Success

Successful JSON responses use one envelope:

```json
{
  "data": {
    "id": "resource-id"
  }
}
```

The HTTP status is authoritative and is not duplicated in the success body.
Use `successResponse(data)`; do not construct response envelopes in individual
routes.

### Errors

Errors follow [RFC 9457 — Problem Details for HTTP APIs](https://www.rfc-editor.org/rfc/rfc9457),
with a stable `code` extension:

```json
{
  "type": "about:blank",
  "title": "Not Found",
  "status": 404,
  "detail": "The requested resource was not found.",
  "code": "NOT_FOUND"
}
```

The `status` field mirrors the HTTP status because RFC 9457 defines it as part
of the problem-details document. `error-handler.ts` is the single place that
maps application errors to HTTP status codes and public error payloads.
Unexpected errors become a generic 500 response; internal messages and stack
traces must not be sent to clients.

Use `ApplicationError` for expected application failures. Domain-specific
errors remain in their owning feature and are translated by an application
boundary before reaching HTTP. Do not throw arbitrary strings or handcraft
error responses inside routes.

## Logging and observability

Use the `Logger` application port in API code. The infrastructure adapter emits
structured JSON logs to stdout/stderr. HTTP requests record method, path, status,
and duration. Errors are serialized centrally; stack traces are emitted only
in development.

Do not write ad hoc console output in API routes or application code. Logging
is not distributed tracing or metrics; add telemetry exporters only when the
deployment requires those signals.

## Constants and finite vocabularies

Use named constants or typed schemas for finite vocabularies such as statuses,
roles, event names, error codes, and protocol states. Derive union types from
`as const` objects, tuples, or schemas rather than maintaining duplicate
handwritten unions.

Keep values near the feature or contract that owns them. Do not replace every
string literal with a constant: human-readable copy, URLs, schema messages, and
one-off values are not automatically dictionaries. Choose explicit constants
when they improve consistency or prevent drift.

## Code structure and complexity

Responsibility, cohesion, readability, and change locality matter more than
arbitrary line counts. There are no universal file-size or function-size limits.

Treat growing complexity as a signal to review, not an automatic instruction to
split. Consider extraction when a unit has multiple reasons to change, mixes
unrelated concerns, hides meaningful behavior, or is difficult to test. Do not
split code solely to satisfy a numeric threshold.

Prefer duplication over a premature abstraction when similar code has different
intent. Consider shared abstractions when repeated behavior has the same meaning
and is expected to change for the same reason. Avoid boolean/mode parameters
that make one abstraction serve unrelated use cases.

Use early returns and keep nesting understandable, but do not contort code to
satisfy a fixed nesting or branch count. A function may have several parameters
when that is the clearest representation of its contract; introduce an options
object when it improves readability or extensibility, not merely to meet a cap.

## Tests

Tests may live beside the code they cover or in a domain-appropriate `test/`
directory. Choose placement that keeps ownership clear and avoids awkward
production imports. Test through public behavior and meaningful boundaries;
do not require every module to have a test file.

Prefer focused unit tests for isolated logic, integration tests for real
collaborations and persistence, and end-to-end tests for critical user journeys.
The proportions depend on the system and risk; do not treat a fixed testing
pyramid percentage as a quota.

## Tooling and quality checks

The repository currently uses Bun, TypeScript, Bun 1.4.5, TypeScript 6.0.3, Next.js 16.5.1,
React 19.3.1, Zod 4.6.7, Drizzle ORM 0.45.4, and ESLint 10.16.0. Treat the workspace manifests and
`bun.lock` as the source of truth for installed versions. Check the installed
package documentation before using version-sensitive APIs; do not copy examples
written for a different major or minor version without verifying compatibility.

Run the repository's available checks that are relevant to the change. Report
which commands actually ran and their results. Tooling is an implementation of
selected safeguards, not the definition of the architecture. If an automated
rule conflicts with this document or blocks a reasonable implementation,
document the mismatch rather than distorting the design to satisfy the rule.

## References

- [Clean Architecture — Robert C. Martin](https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html)
- [RFC 9457](https://www.rfc-editor.org/rfc/rfc9457)
- [Zod documentation](https://zod.dev/)
- [Next.js documentation](https://nextjs.org/docs)
- [React documentation](https://react.dev/)
- [Bun documentation](https://bun.sh/docs)
