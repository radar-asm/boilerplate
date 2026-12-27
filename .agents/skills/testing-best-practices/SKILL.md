---
name: testing-best-practices
description: Use when writing, reviewing, or modifying tests. Covers behavioral assertions, test isolation, factories, mocks, integration boundaries, and practical coverage.
---

# Testing Best Practices

Tests should provide evidence that behavior is correct and should fail when
that behavior regresses. Follow the repository's installed runner and test
conventions; this repository currently uses Bun's test runner.

## Test behavior

- Test public behavior and meaningful contracts rather than private methods or
  implementation details.
- Use exact expected values and assert important side effects, not only response
  status codes or object shapes.
- Keep each test focused on one behavior.
- Use descriptive names that state the behavior and relevant scenario.
- Cover important boundaries: valid input, invalid input, empty results,
  relevant limits, and failure paths.
- Avoid tests that simply repeat the implementation's calculation or constants.

## Structure and data

- Arrange, Act, Assert should be easy to distinguish.
- Create fresh mutable state per test. Tests must not depend on execution order.
- Use small factories or builders when they reduce repetitive setup; do not
  introduce a factory for a single trivial object.
- Keep fixtures close to the tests or domain that owns them.
- Parameterize repetitive cases when the cases share the same behavior.
- Test files may be colocated with implementation or placed in an appropriate
  `test/` directory, following the repository architecture.

## Mocks and integration

- Mock external systems at a boundary when real integration is impractical.
- Avoid mocking internal collaborators merely to assert that a method was called.
- Keep mocks faithful to the real dependency's types and documented behavior.
- Use integration tests when correctness depends on collaboration between
  modules, HTTP handling, persistence, or serialization.
- Keep end-to-end tests focused on critical user journeys and cross-boundary
  behavior.

## Test runtime and coverage

- Prefer fast, deterministic tests. Avoid arbitrary sleeps, shared mutable
  fixtures, fixed unique values, and swallowed timeouts.
- Do not impose a fixed unit/integration/E2E percentage. Choose coverage based
  on risk, complexity, and the cost of regression.
- Do not test framework internals or behavior already guaranteed by a stable
  third-party library.
- A green suite is useful evidence, not proof that every behavior is covered.
  Review whether assertions would catch the likely regressions.

## Optional deeper techniques

The supporting references in this directory describe mutation testing,
property-based testing, and fast-test design. Use them only when the technique
fits the problem and the required tooling is installed or intentionally added.
Do not assume Stryker, fast-check, Python, pytest, or other tools are part of
this repository unless the workspace manifests confirm it.

## Completion

Run the focused tests and relevant repository checks. Never claim a test or
quality gate passed unless it was actually executed. Report skipped checks and
known gaps.
