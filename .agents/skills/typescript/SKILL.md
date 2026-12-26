---
name: typescript
description: TypeScript type safety and code conventions for this repository. Use when editing TypeScript or TSX code, public interfaces, asynchronous code, or error handling.
---

# TypeScript

Follow the installed TypeScript version and the repository's compiler configuration.
Prefer types that describe actual runtime guarantees; do not use the type system
to conceal uncertainty.

## Type safety

- Prefer inference when the type is obvious; add annotations at public boundaries
  and where they improve readability.
- Avoid `any`. Use `unknown` for untrusted or not-yet-narrowed values.
- Narrow external data before using it. Validate runtime input with the repository's
  Zod contracts at system boundaries.
- Prefer discriminated unions for state and result variants.
- Use `interface` or `type` according to the shape and composition needed; neither
  is a universal requirement.
- Avoid unsafe casts and non-null assertions. When an exceptional suppression is
  unavoidable, keep it narrow and explain why it is safe.
- Do not use `@ts-ignore` or `@ts-nocheck` to silence unresolved errors.

## Async and I/O

- Prefer promise-based APIs for new I/O code when the surrounding API supports them.
- Do not expand a synchronous call chain into asynchronous code without considering
  its callers and contract.
- Handle rejected promises deliberately. Avoid fire-and-forget promises unless
  their lifecycle and failure handling are explicit.
- Use `Promise.all` for independent operations when concurrent execution is safe;
  preserve ordering and failure semantics where they matter.

## Imports and exports

- Follow the repository's configured import ordering and type-import conventions.
- Prefer named exports for ordinary modules. Use default exports where required by
  Next.js route conventions or another framework/tool contract.
- Avoid adding barrel files solely to shorten import paths.

## Reuse

- Search the repository for an existing implementation before introducing a
  generic helper or another dependency.
- Reuse code only when the shared behavior has the same intent and ownership.
- Keep feature-specific types and helpers with their owning feature. Put contracts
  crossing the API/frontend boundary in `packages/shared`.

## Logging and errors

- Use the API Logger port where required by the backend architecture.
- Do not log secrets, credentials, tokens, or unnecessary personal data.
- Preserve useful error context internally without exposing stack traces or
  implementation details to API clients.
