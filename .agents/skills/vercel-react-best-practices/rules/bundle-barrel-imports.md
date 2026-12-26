---
title: Use Barrel Files Deliberately
impact: HIGH
impactDescription: Avoid large dependency barrels and accidental module-graph expansion
tags: bundle, imports, tree-shaking, barrel-files, performance
---

## Use Barrel Files Deliberately

Barrel files (\`index.ts\`) are useful as **intentional public module boundaries** inside an application. They let a feature expose a stable API without forcing consumers to know its internal folder layout.

\`\`\`ts
// features/orders/index.ts — explicit public API
export { OrderList } from "./components/order-list";
export { useOrders } from "./hooks/use-orders";
export type { Order, OrderStatus } from "./types/order";
\`\`\`

\`\`\`ts
// A route or another feature imports the public API
import { OrderList } from "@/features/orders";
\`\`\`

Keep these constraints:

- Create a feature-root \`index.ts\` only when there are public exports to expose.
- Re-export named symbols explicitly. Avoid broad \`export *\` chains.
- Do not re-export another feature's implementation from a feature barrel.
- Do not import a feature's private files from another feature. Import through its public entrypoint.
- Keep internal imports within one feature direct when that avoids cycles and unnecessary indirection.
- Do not create a barrel in every leaf directory automatically. A barrel is a contract, not decoration.
- Watch for circular dependencies. A barrel must not become a dependency hub.

### Third-party package barrels are a different problem

Large third-party packages may expose thousands of exports from one entrypoint. Importing from those barrels can increase module analysis, dev-server startup, build time, and cold-start costs. This is not a reason to ban small, explicit feature entrypoints in application code.

For third-party packages:

1. Prefer documented package subpath imports when they are stable and typed.
2. Use Next.js import optimization for supported large packages when appropriate.
3. Do not deep-import undocumented internal package paths just to bypass a barrel.
4. Measure build or dev-server impact before adding optimization configuration.

\`\`\`tsx
// Fine for a deliberately optimized package with a documented public API
import { Check, Menu } from "lucide-react";
\`\`\`

Next.js can optimize imports from supported packages, and Turbopack analyzes imports automatically in supported workflows. Avoid assuming every barrel is expensive or that tree-shaking always removes the cost.

References:
- [Next.js project structure and organization](https://nextjs.org/docs/app/getting-started/project-structure)
- [Next.js local development performance](https://nextjs.org/docs/app/guides/local-development)
- [How Vercel optimized package imports in Next.js](https://vercel.com/blog/how-we-optimized-package-imports-in-next-js)
