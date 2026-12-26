# Avoid Hasty Abstractions

Duplication is not automatically technical debt. A wrong abstraction couples
callers that only happen to look alike and often grows flags, modes, and
conditionals to accommodate unrelated behavior.

## Compare intent, not shape

Before extracting shared code, ask:

1. Do the call sites represent the same domain concept?
2. Would they change for the same business or technical reason?
3. Can the abstraction have a precise name?
4. Can it expose a small, stable contract without caller-specific flags?
5. Does it reduce meaningful complexity rather than add indirection?

If callers have different invariants or are expected to evolve independently,
keep their implementations separate—even if they currently look similar.

## Warning signs

- A generic helper named `process`, `handle`, `manage`, or `doStuff`.
- Boolean or string-mode parameters that switch between unrelated behaviors.
- A base class whose subclasses override most of its orchestration.
- A shared utility that imports feature-specific modules.
- A helper whose configuration is more complex than the duplicated code.
- Changes for one caller routinely break another caller.

These are signals to reconsider the abstraction, not mechanical prohibitions.
A boolean parameter or single-use helper can be justified when it represents a
real contract or isolates meaningful complexity.

## When extraction is useful

Extract when behavior has a stable shared meaning, multiple callers genuinely
need it, or a helper creates a useful boundary around complex logic or side
effects. The number of occurrences is evidence, not a rule: the Rule of Three
can prompt a review, but should not decide the design.

## When an abstraction is wrong

1. Identify which callers have different intent or change independently.
2. Move caller-specific behavior back to the owning modules.
3. Remove unnecessary flags and indirection.
4. Reconsider whether a smaller shared primitive still has a clear purpose.

Prefer a little duplication over coupling unrelated behavior. Prefer a shared
abstraction when it represents a real concept—not merely a repeated shape.
