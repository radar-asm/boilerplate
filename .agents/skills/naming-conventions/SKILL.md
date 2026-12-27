---
name: naming-conventions
description: Naming standards for TypeScript and JavaScript symbols, React components and hooks, files, directories, and REST APIs. Use when creating or reviewing code, endpoints, or folder structures.
---

# Naming Conventions

Names should describe what a symbol represents or does from the perspective of
its caller. If a comment is needed to explain what a name means, consider
renaming it.

## Functions

- Use a meaningful verb + noun in camelCase: `getUserById`,
  `formatDeltaValue`, `parseScanPayload`.
- Choose verbs that describe the actual operation and side effects:
  `revokeApiKey`, `persistScanResult`, `syncAlerts`.
- Avoid vague names such as `handleData`, `processStuff`, or `doWork`.
- Boolean-returning predicates should normally start with `is`, `has`,
  `can`, or `should`.
- Do not name a mutating or creating operation as a read-only `get`:
  prefer `getOrCreateScan` when it may create data.

## Variables and constants

- Use descriptive camelCase nouns for variables.
- Use plural names for collections and singular names for individual items.
- Short names such as `i`, `ip`, or `row` are acceptable in small, local
  scopes where their meaning is obvious.
- Avoid Hungarian notation and type-encoding prefixes.
- Use `UPPER_SNAKE_CASE` for genuinely fixed configuration or finite constants,
  not for every variable declared with `const`.
- Include units in names when they prevent ambiguity:
  `timeoutMs`, `payloadBytes`, `itemCount`.

## React

- Name components with PascalCase nouns: `UserProfile`, `ScanResults`.
- Name event props with `on<Event>`: `onSubmit`, `onValueChange`.
- Name internal event handlers with `handle<Event>`: `handleSubmit`.
- Name custom hooks with `use<Name>` when they actually call Hooks and expose
  a reusable stateful or lifecycle capability. Do not add the `use` prefix to
  an ordinary function that does not use Hooks.
- Prefer domain-specific component names inside a feature. Reserve generic names
  for reusable UI primitives in `shared/components/ui`.

## Files and directories

- Use kebab-case for project-authored source filenames and directories. Framework- or tool-required names such as `page.tsx`, `layout.tsx`, `route.ts`, `SKILL.md`, and `AGENTS.md` are explicit exceptions.
- Prefer descriptive filenames such as `user-profile.tsx`,
  `use-user-session.ts`, or `format-scan-result.ts`.
- Avoid ambiguous catch-all files such as `utils.ts`, `helpers.ts`, or
  `manager.ts`. A directory named `utils/` may be appropriate when it groups
  several cohesive, domain-local utilities.
- Do not create `index.ts` barrels mechanically. Use one only when it defines
  an intentional public entry point.
- Organize by feature/domain ownership, following `docs/architecture.md`.

## REST APIs

- Use plural, kebab-case resource names: `/api/users`, `/api/scan-results`.
- Let the HTTP method express CRUD operations.
- Model non-CRUD operations as explicit action subresources, for example
  `POST /api/scans/{scanId}/cancel`.
- Keep route nesting shallow (normally no more than two resource levels).
- Use one casing convention consistently across an API contract.

## Avoid vague names

Names such as `data`, `info`, `item`, `manager`, `helper`, `utils`,
`temp`, `new`, or `v2` need context or a more specific name. They are not
banned when they are genuinely the clearest local term—for example, `data`
for a generic callback parameter with an obvious type.

## Review checklist

- Does the name describe the meaning, not merely the implementation?
- Does a function name reveal important side effects?
- Are booleans phrased as predicates?
- Are collection and item names distinguishable?
- Are units explicit where relevant?
- Does the file or directory name reflect its responsibility?
- Does the API route describe a resource or an explicit action?

Semantic quality is reviewed by humans and agents. Do not attempt to enforce
meaning with brittle regular expressions; automated checks should target only
reliably detectable syntax and paths.
