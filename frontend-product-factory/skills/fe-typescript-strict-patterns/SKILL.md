---
name: fe-typescript-strict-patterns
description: >-
  Apply strict TypeScript engineering patterns across React, Next.js, and Angular — discriminated
  unions for UI/API states, exhaustive never checks, satisfies, branded domain IDs, schema-first
  Zod inference, and eliminating unsafe any/as casts.
license: MIT
---

# Strict TypeScript Patterns for Frontend Applications

Read [rules/AGENTS.md](../../rules/AGENTS.md). Let the TypeScript compiler prevent invalid UI states and silent contract bugs at compile time.

## 1. Model UI & Async States with Discriminated Unions

Never model mutually exclusive states with 4 separate booleans (`isLoading`, `isError`, `isEmpty`, `data`):

```ts
export type AsyncState<T, E = ApiProblemDetails> =
  | { status: 'idle' }
  | { status: 'loading' }
  | { status: 'error'; error: E }
  | { status: 'success'; data: T };

function assertNever(value: never): never {
  throw new Error(`Unhandled discriminated union member: ${String(value)}`);
}
```

Use `assertNever(state)` in `switch` defaults so adding a new state or backend enum variant triggers an immediate compile error everywhere it is unhandled.

## 2. Schema-First Contracts (`Zod` / `Valibot`) & Zero Blind Casts

- Define the runtime schema ONCE and derive the TypeScript type via `export type OrderDto = z.infer<typeof OrderDtoSchema>;` — eliminates drift between runtime validation and static types.
- **Ban blind `as Foo` assertions** on `response.json()`, `localStorage`, or URL query params; parse through a schema or explicit type guard (`value is Foo`).
- Never suppress errors with `@ts-ignore` or `@ts-expect-error` without a documented upstream-bug ticket; prefer fixing the type contract.

## 3. High-Leverage Modern TypeScript Idioms

- **`satisfies` operator**: Validate object literals (route maps, design tokens, permission maps) against a contract while keeping narrow literal key inference.
- **`as const` objects over TS `enum`**: Produces zero runtime wrapper overhead, works cleanly with `isolatedModules` / erasable syntax, and maps directly to backend string union enums.
- **Branded IDs** when a screen handles multiple entity IDs (`type OrderId = string & { readonly __brand: 'OrderId' }`) to prevent accidentally passing a `CustomerId` into `getOrder(orderId)`.
- **`noUncheckedIndexedAccess: true`**: Treat `arr[0]` and `record[key]` as `T | undefined` and handle missing elements explicitly.

## Verification

- Run `npx tsc --noEmit` across the entire workspace (including test files and config scripts) with zero errors and zero newly introduced `any` leaks.
