---
name: code-structure
description: Use when creating, editing, splitting, or reviewing modules, functions, classes, or abstractions. Focuses on cohesion, responsibility, change locality, and avoiding premature abstractions.
---

# Code Structure

Structure code around **responsibility and intent**, not arbitrary size or visual similarity.

## Core principles

- **Single responsibility:** a module should have a coherent purpose and a small number of related reasons to change.
- **AHA (Avoid Hasty Abstractions):** duplication is often cheaper than coupling callers through the wrong abstraction.
- **Locality:** keep behavior, types, validation, and tests near the feature or module that owns them.
- **Explicit boundaries:** separate business rules from I/O and transport concerns where that separation improves testability and change isolation.
- **Pragmatism:** do not add layers, interfaces, wrappers, or helpers without a concrete benefit.

## Deciding whether to split

Split a unit when it combines unrelated responsibilities, serves different actors, hides distinct policies, or becomes difficult to understand, test, or change safely.

Do not split solely because a file or function crossed a line count. Size, nesting, parameter count, and branching are review signals—not universal limits. A cohesive unit can be longer than a small but fragmented design.

Before splitting, identify:
1. Which responsibilities change for different reasons?
2. Which behavior belongs to the same feature or module?
3. Does extraction improve naming, testability, or change locality?
4. Does it add indirection or make the call flow harder to follow?

See `SINGLE-RESPONSIBILITY.md` when evaluating cohesion and `AVOID-ABSTRACTIONS.md` before extracting shared behavior.

## Deciding whether to abstract

Do not extract code merely because two blocks look alike.

A shared abstraction is useful when callers share the same intent, invariant, and reason to change. Keep separate implementations when similar code represents different domain behavior or is likely to evolve independently.

Warning signs include:
- A generic name that does not express domain intent.
- Boolean or mode parameters that make one helper serve unrelated use cases.
- A shared module that imports feature-specific behavior.
- A helper that adds indirection without hiding meaningful complexity or enabling reuse.

The Rule of Three is a heuristic, not a gate: two occurrences may already represent a real shared concept, and three occurrences may still be unrelated. Use intent and expected change together to decide.

## Function design

- Prefer clear control flow and early returns where they improve readability.
- Keep one level of abstraction per function when practical.
- Separate side effects from pure computation when doing so makes behavior easier to reason about or test.
- Use an options object when it makes a multi-parameter contract clearer—not to satisfy a numeric cap.
- Do not extract trivial single-use helpers automatically. Extract them when the name clarifies intent or the helper isolates meaningful complexity.

## File and module organization

- Organize code around the owning feature or domain, following `docs/architecture.md`.
- Keep implementation details private unless another module has a real need for them.
- Avoid global dumping grounds such as generic `utils`, `types`, or `constants` modules.
- Do not add barrel files mechanically; expose deliberate public entry points only.

## Review question

The goal is not the smallest file or the fewest repeated lines. The goal is code whose responsibilities, dependencies, and likely change paths are easy to understand.
