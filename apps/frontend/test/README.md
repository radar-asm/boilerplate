# Frontend tests

All frontend tests live under this directory. Do not colocate tests or test fixtures in `src/`.

```text
test/
  unit/          isolated component, hook, and utility tests
  integration/   interactions between frontend modules and boundaries
  e2e/           browser-level user journeys
  fixtures/      reusable test data and fixture builders
  mocks/         test-only mocks and fakes
```

Use descriptive `.test.ts` or `.test.tsx` names. Keep fixtures and mocks under this directory, never in production source.

Import the production module under test directly. Tests may import feature public APIs when verifying integration behavior; unit tests should prefer the narrow module they exercise.
