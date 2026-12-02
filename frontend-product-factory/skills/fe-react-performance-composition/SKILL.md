---
name: fe-react-performance-composition
description: >-
  High-impact React and Next.js performance optimization and scalable component composition
  patterns — eliminating async waterfalls, bundle/barrel bloat, RSC over-serialization,
  unnecessary re-renders, and boolean-prop proliferation (including React 19 APIs).
license: MIT
---

# React & Next.js Performance and Composition Patterns

> Adapted from [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) (`react-best-practices` & `composition-patterns`, MIT).

Prioritize fixes strictly by impact (Critical → Medium):

## 1. Eliminating Waterfalls (CRITICAL)

- **Parallelize independent async work**: Start promises early and combine with `Promise.all(...)` instead of sequential `await` chains in loaders, Server Components, and Route Handlers.
- **Defer `await` into the branch that needs it**: Check cheap synchronous guards (permissions, early returns) before awaiting remote calls.
- **Stream with `<Suspense>`**: Wrap independent slow subtrees in `<Suspense fallback={<Skeleton />}>` so fast UI paints immediately.

## 2. Bundle Size Optimization (CRITICAL)

- **Avoid barrel-file imports (`index.ts`)** on large icon/utility libraries — import directly from leaf modules (or configure Next.js `optimizePackageImports`) to preserve tree-shaking.
- **Lazy-load heavy features**: Use `React.lazy` / `next/dynamic` for charts, rich-text editors, maps, and PDF viewers; load analytics/logging strictly after hydration.

## 3. Server-Side Performance — Next.js RSC (HIGH)

- **Minimize RSC serialization**: Pass only the minimal primitive/DTO props needed by `'use client'` components (never serialize full DB rows or duplicate objects across sibling props).
- **Per-request deduplication**: Wrap repeated server-side lookups in `React.cache(...)`; **never** store request-scoped mutable state in module-level variables.
- **Non-blocking post-response work**: Use Next.js `after(...)` for logging/analytics side effects that should not block the user's response.

## 4. Re-Render & Rendering Discipline (MEDIUM)

- **Derive state during render, NOT in `useEffect`**: Compute filtered lists, counts, and flags inline (or `useMemo` only when genuinely expensive).
- **Never define components inside another component** (destroys DOM & state on every parent render).
- **Keep interaction logic in event handlers**, use functional `setState(prev => ...)`, lazy `useState(() => expensiveInit())`, `startTransition` / `useDeferredValue` for non-urgent search/filter updates, and `useRef` for transient high-frequency values.
- Use explicit ternary `cond ? <A /> : null` instead of `count && <A />` (prevents rendering literal `0`).

## 5. Scalable Component Composition (HIGH)

- **Eliminate boolean-prop explosion** (`isCompact`, `hasFooter`, `showAvatar`, `isEditing`...): Use **Compound Components** sharing context (`<Card><Card.Header /><Card.Body /><Card.Footer /></Card>`) and explicit named variants.
- **Prefer `children` composition** over `renderHeader`/`renderItem` prop sprawl.
- **React 19+**: Pass `ref` directly as a regular prop (no `forwardRef` wrapper needed) and prefer `use(Context)` / `useActionState` / `useOptimistic` where supported.

## Verification

- Audit production bundle output (`vite build` / `next build`), check network waterfall in browser DevTools/Playwright, and confirm React strict-mode tests pass with zero warnings.
