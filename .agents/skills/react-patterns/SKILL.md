---
name: react-patterns
description: React 19.2 and Next.js 16 App Router patterns used in this repository. Use when writing or reviewing React components, hooks, server/client boundaries, forms, or component composition.
metadata:
  origin: ECC
---

# React Patterns

Apply React's current programming model while respecting this repository's
Next.js App Router architecture. The installed workspace versions are React
19.2.4 and Next.js 16.5.1; check the installed package documentation when an
API is version-sensitive.

## Core principles

- Render should remain pure. Derive values from props and state during render
  instead of synchronizing derived state through effects.
- Use effects to synchronize with external systems, not to derive ordinary UI
  state or respond to user interactions that belong in event handlers.
- Prefer composition over inheritance and explicit component APIs over
  collections of unrelated boolean props.
- Keep state as local as practical. Lift it only to the nearest owner that needs
  to coordinate it; use context or an external store when there is a real
  cross-tree requirement.
- Do not memoize by default. Use memoization when profiling or a concrete
  dependency/identity requirement demonstrates a benefit.

## Hooks

- Call Hooks at the top level of function components or custom Hooks.
- Keep subscription, timer, and event-listener cleanup paired with setup.
- Use functional state updates when the next value depends on the previous one.
- Extract a custom Hook when it gives a meaningful reusable capability or
  isolates complex stateful behavior. Do not extract merely because two
  components contain similar lines.

## Server and Client Components

Server Components are the default in the App Router. Add `"use client"` only
at the smallest boundary that needs state, effects, event handlers, or browser
APIs.

- Server-to-client props must be serializable.
- Do not import a Server Component into a Client Component. Compose server
  content through props such as `children`.
- Keep route files focused on routing and composition; feature UI and behavior
  belong in `features/<feature>/`.
- Frontend data access must respect the API boundary in
  `docs/architecture.md`. Do not import Drizzle, database clients, or backend
  infrastructure into frontend code.
- Authenticate and authorize mutations on the server. A hidden UI control is
  not an authorization check.

### Next.js App Router params

In the installed Next.js 16 version, route `params` are asynchronous. Await
them before accessing their values:

```tsx
type ProductPageProps = {
  params: Promise<{ productId: string }>;
};

export default async function ProductPage({ params }: ProductPageProps) {
  const { productId } = await params;
  const product = await getProduct(productId);

  if (!product) notFound();

  return <ProductView product={product} />;
}
```

`getProduct` represents a server-side API/service function, not direct database
access from the page. Consult the installed Next.js docs before using request
APIs, caching, route handlers, or other version-sensitive behavior.

## Forms and mutations

React 19 provides `useActionState`, `useOptimistic`, and form Actions.
Use them when they simplify the interaction and fit the existing server/API
contract; they are not mandatory for every form.

Server Actions are public mutation entry points: validate input, authenticate
the caller, authorize the target resource, and call the application's API
boundary. Do not place database access or business rules directly in a
Server Action.

Use controlled inputs when their value drives other UI, formatting, or
continuous validation. Otherwise, native form submission may be simpler.

## Data fetching and state

- Prefer server-side data loading for route data when it fits the App Router.
- Use the existing API client/service boundary rather than calling persistence
  code from frontend components.
- Avoid effect-driven fetch loops for ordinary application data.
- Add a client-side server-state library only when the product needs caching,
  invalidation, optimistic updates, or synchronization that the current stack
  does not already provide. Do not assume TanStack Query or SWR is installed.

## Composition and accessibility

- Use children and named slots for flexible composition.
- Compound components and context are useful for complex controls with shared
  state, not a default wrapper for simple components.
- Prefer semantic HTML and native controls.
- Every interactive element must be keyboard accessible and have an accessible
  name. Associate form fields with labels and manage focus for dialogs and
  other modal interactions.

## Lists and performance

- Use stable keys based on item identity, not array position when items can
  reorder, insert, or disappear.
- Virtualize only when list size and rendering cost justify the added
  complexity and dependency.
- Avoid module-level mutable request state in server-rendered code.
- Parallelize independent asynchronous operations when doing so preserves
  failure and ordering semantics.

## Examples and references

Use the installed React and Next.js documentation for exact API contracts:
- https://react.dev/
- https://nextjs.org/docs
- `apps/frontend/node_modules/next/dist/docs/`

The Vercel skills in this repository provide optional deeper performance and
composition examples. Apply them in context; they do not override the
repository's feature boundaries or require abstractions that the use case does
not need.
