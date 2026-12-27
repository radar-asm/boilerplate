---
name: tdd
description: Test-driven development using a red-green-refactor loop. Use when a behavior change benefits from test-first implementation or when the user explicitly requests TDD.
---

# Test-Driven Development

TDD is a workflow for discovering and verifying behavior through small,
observable steps. Use it when it improves feedback and confidence; do not turn
the process into a ceremony that blocks straightforward changes.

## Choose the test boundary

Identify the public behavior or contract that should remain correct. Prefer
existing public interfaces and meaningful integration boundaries over private
implementation details.

You do not need user approval for every test seam. Ask only when the expected
behavior, public contract, or ownership boundary is genuinely ambiguous or
when choosing a seam would materially change the design.

Before writing a test:
- Inspect the existing implementation and tests.
- Check relevant ADRs and domain terminology when present.
- Determine what observable behavior should fail before the fix and pass after it.
- Use the repository's installed test runner and conventions.

## Red-green-refactor

1. **Red:** add one focused test that demonstrates the missing or incorrect
   behavior. Confirm that it fails for the expected reason.
2. **Green:** make the smallest implementation change that satisfies the test.
3. **Refactor:** improve the code while keeping the test green. Refactoring is
   allowed after behavior is covered; it is not forbidden from the workflow.
4. Repeat for the next meaningful behavior.

Work in vertical slices. Avoid writing a large batch of tests for behavior that
has not yet been understood or implemented.

## Test quality

- Test externally observable behavior, not private method calls or incidental
  implementation structure.
- Keep expected values independent from the implementation.
- Mock external boundaries when necessary; avoid mocking the system under test.
- Ensure mocks reflect the real dependency contract.
- Cover relevant failure paths and edge cases without attempting to test every
  theoretical input.
- Do not add redundant tests that provide no additional confidence.

## Finish

Run the focused test and relevant repository checks. Inspect the diff, update
callers and fixtures affected by the change, and report checks that were not run.
