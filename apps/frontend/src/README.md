# Frontend structure

This app uses the Next.js App Router. Keep the routing layer small and add
structure only when the application needs it.

```text
src/
  app/
    about/
      page.tsx
    globals.css
    layout.tsx
    not-found.tsx
    page.tsx
  features/
    <feature>/
      components/
      hooks/
      services/
  shared/
    components/
    hooks/
    lib/
```

- `app/` contains Next.js route files, layouts, metadata, and route-level
  composition. A folder becomes a URL segment; `page.tsx` exposes the route.
- `features/` is created as features grow. Keep feature-specific UI and logic
  together instead of filling route files with implementation details.
- `shared/` is for code reused across features and with no feature ownership.
- Add subdirectories such as `components/`, `hooks/`, or `services/` only
  when there is a real file to put there.
- Server Components are the default. Add `"use client"` only to components
  that need client-side interactivity or browser APIs.

For the repository-wide dependency boundaries, see `docs/architecture.md`.
