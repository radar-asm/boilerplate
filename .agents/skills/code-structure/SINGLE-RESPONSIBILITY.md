# Cohesion and Single Responsibility

A module should have a coherent purpose and a limited set of related reasons to
change. Single Responsibility does not mean one method per file or one tiny
function per operation; it means that the code belongs together conceptually.

## Questions for reviewing a unit

- Does it serve one feature, policy, or actor?
- Do its parts change together for the same reasons?
- Does it mix domain decisions with transport, persistence, or unrelated I/O?
- Can a reader understand its purpose from its name and public interface?
- Would splitting it make dependencies and control flow clearer, or merely add
  indirection?

A description containing "and" can reveal multiple responsibilities, but it is
not proof by itself. Related steps in one workflow may belong together.

## Complexity signals

File length, function length, branching, nesting, and parameter count are useful
signals for review. They are not hard limits and do not dictate an automatic
extraction.

When a unit grows, look for:
- Multiple independent reasons to change.
- Branches representing separate policies or use cases.
- Repeated side effects mixed with domain computation.
- Hidden state or dependencies that make testing difficult.
- A public interface that is harder to use than the behavior it exposes.

Refactor only when the resulting structure improves cohesion, readability,
testability, or change isolation.

## Separation of concerns

Separate pure computation from side effects when the distinction is meaningful.
Keep HTTP concerns in the transport layer, use-case orchestration in application
code, business rules in the domain, and concrete I/O in infrastructure, as
defined in `docs/architecture.md`.

Do not introduce an abstraction boundary just to mirror a diagram. The boundary
must protect a real dependency or change direction.

## When not to split

Keep code together when:
- Its parts form one cohesive workflow.
- The parts change together and are understood as one concept.
- Extraction would require passing many implementation details through several
  layers.
- A helper would only rename a trivial expression without improving meaning.
- The proposed split is motivated only by a line count or style preference.

The purpose of SRP is to make change safer and more local—not to maximize the
number of files.
