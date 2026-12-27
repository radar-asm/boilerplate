# Feature Planner Inspection Toolkit

All commands are read-only, offline, and run from the repository root. They do not install dependencies, connect to databases, execute migrations, modify files, or run tests.

## Commands

| Command | Purpose |
|---|---|
| `bun scripts/feature-planner/project-context.mjs` | Workspace structure, manifests, commands, runtime indicators, and agent instructions. |
| `bun scripts/feature-planner/project-knowledge.mjs` | Documentation, ADRs, contracts, guidelines, and staleness candidates. |
| `bun scripts/feature-planner/architecture-map.mjs` | Source module candidates, import relationships, entrypoints, and circular-dependency candidates. |
| `bun scripts/feature-planner/api-inventory.mjs` | HTTP route, middleware, validation, and service-call candidates. |
| `bun scripts/feature-planner/event-inventory.mjs` | Event producer, consumer, event-name, and channel candidates. |
| `bun scripts/feature-planner/data-model-report.mjs` | Migration/schema definitions, data access, validation, constraints, and transaction candidates. |
| `bun scripts/feature-planner/test-inventory.mjs` | Test files, test commands, and coverage artifacts. |
| `bun scripts/feature-planner/frontend-inventory.mjs` | Frontend routes, components, hooks, API clients, forms, state, and realtime candidates. |

## Arguments

- `--json`: emit machine-readable JSON.
- `--format json|text`: choose output format (default: text).
- `--scope path`: limit discovery to a repository-relative path.
- `--root path`: inspect a different repository root (default: current directory).
- `--help`: print usage.

Example:

```bash
bun scripts/feature-planner/project-context.mjs --json
bun scripts/feature-planner/architecture-map.mjs --scope apps/api --format json
bun scripts/feature-planner/frontend-inventory.mjs --scope apps/frontend
```

## Output contract

JSON output has this shape:

```json
{
  "tool": "tool-name",
  "status": "success | partial | failed",
  "scope": "inspected-scope",
  "findings": [
    {
      "category": "finding-category",
      "description": "Evidence-backed description",
      "evidence": [{ "path": "relative/file.ts", "line": 12, "excerpt": "source excerpt" }],
      "confidence": "high | medium | low"
    }
  ],
  "limitations": ["Explicit limitations"]
}
```

A missing optional area or unreadable directory produces a partial result, not a successful complete inspection. Invalid arguments and unexpected errors produce a failed result and a non-zero exit code.

## Dependencies

- Bun runtime (already required by this repository).
- Node.js built-in filesystem and path modules.
- The repository's existing `madge` development dependency, reused by `architecture-map` for dependency graphs and circular-dependency detection.
- No new packages or network access.

## Limitations

These are static discovery tools, not semantic program analyzers. Framework-specific routing, aliases, generated code, dynamic imports, indirect event wiring, ORM abstractions, runtime authorization, and actual database state may not be fully inferred. Treat findings as navigation evidence, inspect source files, and verify relationships before using them in a feature specification. Dependency declarations are not proof of active use. No test suite is run automatically.
