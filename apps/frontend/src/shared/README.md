# Shared frontend

Cross-feature code with no single feature owner belongs here. Organize it by responsibility:

- `components/`: reusable UI components.
- `hooks/`: custom hooks consumed by multiple features.
- `providers/`: application-wide or cross-feature React contexts/providers that are not owned by one feature.
- `api/`: shared HTTP transport clients and request helpers.
- `utils/`: pure utilities consumed by multiple features.

Feature-specific behavior stays in `src/features/<feature>`; App Router entrypoints and application-wide provider composition stay in `src/app`. Create folders only when they have a real consumer. A shared module must not import feature code.
