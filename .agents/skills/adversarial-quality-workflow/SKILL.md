---
name: adversarial-quality-workflow
description: "Use for every non-trivial feature, business-rule change, persistence change, API contract change, security-sensitive change, or bug fix. Runs the full quality cycle: functional tests, independent adversarial testing, evidence-backed bug reproduction, fixes, regression tests, and final verification."
---

# Adversarial Quality Workflow

## Purpose

Treat a feature as complete only after its expected behavior is tested, the implementation has been challenged with adversarial scenarios, confirmed defects have been fixed, and the complete relevant suite passes.

The workflow has distinct responsibilities:

1. **Build** the requested behavior.
2. **Specify** expected behavior with functional tests.
3. **Attack** the implementation with tests designed to falsify its assumptions.
4. **Triage** every finding and prove whether it is a defect.
5. **Repair** confirmed defects with regression tests.
6. **Verify** the final state and report evidence.

Do not collapse these stages into a single claim that "tests pass". Report the evidence for each stage.

## 1. Establish scope and safety

Before editing:

1. Read repository instructions and the relevant skill index.
2. Inspect the current implementation, its callers, persistence model, migrations, events, and existing tests.
3. State the requested behavior, acceptance criteria, and the files expected to change.
4. Identify the required test environment and verify its target before running tests.
5. Determine the risk tier below.

Keep changes limited to the requested behavior and the tests needed to validate it. If an unrelated defect is discovered, record it separately and leave it unchanged unless it blocks safe completion or the user authorizes expanding scope.

### Environment safety

- Use isolated local or dedicated test infrastructure.
- Verify database name, host, environment variables, and destructive-test safeguards before running integration, fuzz, stress, or cleanup operations.
- Never run destructive tests, migrations, fixtures, load tests, or cleanup against production or an environment whose identity is uncertain.
- Do not assume a variable named `test` or `staging` proves the target is safe; inspect the effective connection configuration.
- Preserve reproducibility: record the command, environment profile (without secrets), and random seed for generated scenarios.

**Completion criterion:** scope, acceptance criteria, risk tier, and safe test target are explicit before implementation or destructive testing begins.

## 2. Select the testing depth

Choose depth based on the behavior's failure impact, not on how many lines changed.

| Tier | Typical changes | Required validation |
| --- | --- | --- |
| Standard | Isolated presentation or deterministic helper with no persistent/business side effects | Focused unit tests, applicable static checks, build |
| Integration | Business rules, API behavior, persistence, state transitions, authorization, events | Functional tests, integration/contract tests where relevant, negative cases, regression suite |
| Adversarial | Concurrency, money, inventory, sessions, multi-tenant isolation, security boundaries, distributed state, destructive workflows | Integration tier plus invariant tests, adversarial sequences, concurrency tests, fuzz/property-based tests where useful, consistency checks |

Use the highest tier justified by the risk. A feature that changes persistent state or coordinates multiple actors is at least Integration. Use Adversarial for race-sensitive or financially/security-critical behavior.

Do not add a testing framework or dependency speculatively. Inspect the repository's installed tools and current test conventions first.

## 3. Implement the feature

Implement only the agreed behavior.

- Preserve existing architecture, naming, dependency direction, and repository conventions.
- Validate inputs at system boundaries and enforce persisted invariants at the strongest appropriate layer.
- Make state-changing operations atomic where required.
- Design retryable operations to be idempotent where duplicate delivery or retries are possible.
- Keep authorization and tenant/resource ownership checks explicit.
- Avoid unrelated refactors and opportunistic cleanup.

For non-trivial behavior, define invariants before relying on example-based tests. An invariant is a property that must remain true across all valid operation sequences.

Examples:
- A bounded quantity always remains within its allowed range.
- A monotonic counter never decreases.
- A closed resource cannot transition back through an unauthorized path.
- A transaction never applies the same financial or inventory effect twice.
- One tenant cannot observe or mutate another tenant's data.
- A derived total agrees with its independently calculated source components.

## 4. Functional testing

Write and run tests for the requested contract before adversarial exploration.

Cover the applicable categories:

- Happy path and ordinary user journeys.
- Boundary values: minimum, maximum, zero, empty, and just-outside limits.
- Invalid types, missing fields, malformed values, and unexpected combinations.
- State transitions, including invalid transitions.
- Authorization, ownership, and tenant isolation.
- Persistence and database constraints.
- API contracts and emitted events.
- Failure paths, rollback, retries, and duplicate requests.
- Existing behavior that must remain unchanged.

Tests must assert externally observable behavior and persisted state where relevant. Avoid tests that merely duplicate the implementation's internal algorithm.

**Completion criterion:** acceptance criteria map to named tests, and the focused functional suite has been executed with exact results recorded.

## 5. Adversarial audit

Run a separate audit pass whose goal is to falsify the implementation, not to confirm the intended design. Re-read the implementation and tests as an independent reviewer. Look for assumptions the functional tests did not challenge.

Build an attack matrix from the feature's invariants and boundaries. Select relevant techniques rather than mechanically applying every technique to every feature.

### 5.1 Invariant testing

For each invariant, test:
- The normal operation.
- The nearest invalid boundary.
- Repeated operations.
- Reversed or unexpected operation order.
- Interleavings with related state transitions.
- Failure between steps.
- Retry or duplicate execution.

Use an independent oracle where practical. Do not calculate expected results by calling the same production helper that the test is supposed to verify.

### 5.2 Concurrency and transaction testing

For shared mutable state, test genuinely overlapping operations against the real persistence engine used by the application.

Consider:
- Simultaneous increments/decrements or competing updates.
- Two writers starting from the same initial value.
- Concurrent operations approaching a hard limit.
- Update racing with close, delete, cancellation, or state transition.
- Reads while writes are in flight.
- Duplicate requests and retry after timeout.
- Event publication racing with commit or rollback.
- Multiple requests sharing one resource but belonging to different tenants.

Use synchronization barriers or latches to coordinate overlap. Do not call sequential requests a concurrency test. Assert final persisted state, affected-row counts, returned values, and emitted events as applicable.

A lock in the source code is not proof of correctness. Verify the actual transaction boundaries, isolation behavior, lock target, and query predicates under concurrent execution.

### 5.3 Sequence and state-machine testing

Model the feature as states and allowed operations. Generate meaningful sequences such as:

- Create/open resource.
- Read current state.
- Mutate state.
- Perform related business operation.
- Retry or duplicate a request.
- Trigger cancellation, return, close, or reopen.
- Change configuration that may affect the resource.
- Read through each relevant API or consumer.

After each operation, assert invariants. Keep failing sequences minimal and reproducible. Preserve the seed and operation trace for randomized runs.

### 5.4 Property-based testing and fuzzing

Use the repository's existing property-based or fuzzing tools when available and justified.

Generate values around boundaries and combinations of:
- Missing, null, empty, and unexpected fields.
- Negative, zero, fractional, maximum, and oversized numbers.
- Unicode, whitespace, long strings, and malformed identifiers.
- Repeated, reordered, and duplicate operations.
- Valid and invalid state combinations.

Constrain generators to meaningful domain inputs as well as malformed inputs. A random crash is not automatically a product defect: identify the violated contract and minimize the input.

### 5.5 Data integrity and consistency

Check consistency across all representations of the same business fact:

- API response versus persisted state.
- Materialized totals versus independently calculated totals.
- Parent/child records and foreign-key relationships.
- Database constraints versus application validation.
- Snapshots versus later configuration changes.
- Event payloads versus committed state.
- Cancellation/return semantics versus actual resource consumption.
- Partial success and rollback behavior.

Check decimal precision, rounding, unit conversion, time boundaries, and duplicate application wherever relevant.

### 5.6 Security and isolation

Where applicable, attempt:
- Unauthenticated and under-privileged access.
- Cross-tenant and cross-resource identifier substitution.
- Access after ownership or status changes.
- Direct persistence-layer writes that bypass the API.
- Over-posting and unexpected writable fields.
- Event-stream or notification leakage.
- Replay, duplicate submission, and idempotency-key misuse.

Distinguish the application's trust boundary from privileged database/operator access. A database constraint is appropriate for data invariants; workflow authorization may require a controlled write boundary, trigger, or restricted database role. Do not label every direct database mutation a product vulnerability without establishing the threat model.

**Completion criterion:** the audit has a documented invariant/attack matrix, executed relevant adversarial tests, and retained exact commands, results, and seeds. Unexecuted scenarios are explicitly listed as limitations.

## 6. Record and classify findings

Create a concise audit report in the repository's established location or the task's agreed report location. Do not invent a new documentation hierarchy if one already exists.

Every finding must include:

- Stable identifier.
- Status: Confirmed, Unverified, Rejected/False Positive, or Blocked.
- Severity and rationale.
- Affected behavior and component.
- Preconditions and exact reproduction steps.
- Expected result and actual result.
- Evidence: failing test, assertion, logs, query result, or trace.
- Environment and seed, where relevant.
- Likely root cause, clearly separated from observed evidence.
- Suggested remediation.

Severity should reflect exploitability, impact, affected users/data, and likelihood. Do not inflate severity because a finding sounds alarming. Separate a confirmed defect from a design concern or missing defense-in-depth control.

A finding is **Confirmed** only when a repeatable test or procedure demonstrates a violated requirement or invariant. If it cannot be reproduced, keep it Unverified and explain what evidence is missing.

## 7. Reproduce before fixing

For each finding:

1. Create or isolate a focused automated regression test.
2. Run it against the unfixed implementation and capture the failure.
3. Repeat it enough to establish whether it is deterministic; for probabilistic failures, retain the seed and repeat strategy.
4. Verify the failure is not caused by test contamination, shared state, cleanup order, clock assumptions, network instability, or an incorrect oracle.
5. Minimize the scenario while preserving the failure.
6. Confirm the expected behavior from requirements, domain rules, or an explicit product decision.

Do not change production code during the audit/reproduction stage. Keep the failing test as evidence. If the finding is not a defect, document why and remove or correct any invalid test.

**Completion criterion:** every bug selected for repair has a reproducible failing test against the pre-fix implementation, or is explicitly left unconfirmed.

## 8. Fix confirmed defects

After reproduction and classification, fix confirmed in-scope defects.

- Make the smallest correction that addresses the root cause.
- Keep each fix focused and reviewable.
- Retain the regression test and ensure it fails before the fix and passes after it.
- Add tests for adjacent boundaries only when they are part of the same invariant.
- Re-run relevant adversarial scenarios after each related fix.
- Do not weaken assertions, skip tests, reduce concurrency, or change requirements merely to make the suite green.
- If a fix requires expanding scope, changing a product rule, or altering a public contract, stop and request a decision.

Unrelated findings remain documented and unchanged.

## 9. Final verification

After all approved fixes:

1. Run the focused regression tests.
2. Run the complete applicable functional suite.
3. Re-run the adversarial tests that found defects.
4. Run applicable lint, formatting, type checks, and build using repository-defined commands.
5. Inspect the complete diff against the intended base.
6. Verify no test points at production and no secrets or generated artifacts were introduced.
7. Record every command and its actual exit status.

Do not claim success for checks that were skipped, timed out, or did not execute. Report flaky tests separately from deterministic failures; do not silently retry until green.

**Definition of done:** acceptance criteria are tested; relevant adversarial checks were executed; every repaired defect has a passing regression test; unresolved findings and test limitations are documented; applicable repository checks pass; and the final diff contains only intended changes.

## 10. Final report

Use this structure:

- **Scope:** behavior implemented and files changed.
- **Functional tests:** commands, counts, pass/fail, skipped.
- **Adversarial audit:** techniques and scenarios actually executed.
- **Findings:** confirmed, unverified, rejected, blocked; include severity.
- **Fixes:** root cause, correction, regression test.
- **Final verification:** exact commands and results.
- **Remaining risks:** unresolved findings, untested scenarios, environment limitations.

Never report "bug-free" or "fully secure". State what was tested and what evidence supports the conclusion.
