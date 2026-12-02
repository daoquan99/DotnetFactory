---
name: fe-forms-tables-crud
description: >-
  Implement production-grade enterprise CRUD workflows in React, Next.js, and Angular — complex
  validated forms, multi-step wizards, unsaved-changes guards, server-driven tables with URL-synced
  search/sort/filter/pagination, virtualization, and safe destructive confirmations.
license: MIT
---

# Enterprise Forms, Data Tables & CRUD Workflows

Read [rules/AGENTS.md](../../rules/AGENTS.md), [fe-api-contract-state](../fe-api-contract-state/SKILL.md), and [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Complex Forms & Multi-Step Wizards

- **Single source of validation**: Share one Zod schema (React/Next.js) or Typed Reactive Form / Signal Form validator (Angular) for client feedback AND map server `400` RFC 7807 `errors` back onto matching field names (`setError(field, ...)`).
- **Double-submit prevention**: Disable submit controls + show inline loading indicator while mutating (or use `exhaustMap` in Angular / `isPending` in TanStack Query & React 19 `useActionState`).
- **Preserve user input on error**: Never clear form inputs when a `400`/`409`/`500` API error occurs.
- **Unsaved-changes protection**: Track `isDirty` and prompt before discarding edits on modal close or route navigation.
- **Dynamic field arrays**: Always assign stable domain or generated client keys (never array index!) when adding/reordering/removing rows.

## 2. Server-Driven Data Tables & Filters

- **URL search params as source of truth**: Persist `page`, `pageSize`, `sortBy`, `sortDir`, `q`, and active filters in the URL so users can refresh, bookmark, and use Back/Forward seamlessly.
- **Debounced search + Request cancellation**: Debounce free-text search (~250–350ms), reset `page=1` whenever a filter changes, and cancel in-flight stale queries (`AbortSignal` / `switchMap`).
- **Keep previous page smoothly** (`placeholderData: keepPreviousData` in TanStack Query) while fetching the next page so tables don't flash blank.
- **Large lists & Responsive fallback**:
  - Virtualize lists/tables rendering > ~200 visible rows (`@tanstack/react-virtual` or Angular CDK Virtual Scroll).
  - On mobile (`320px–390px`), switch wide tables to compact stacked cards or an explicitly scrollable container with sticky primary column.

## 3. Destructive & Bulk Actions

- Require an accessible confirmation dialog (`AlertDialog`) naming the exact target record/count before delete/archive/irreversible actions.
- Keep optimistic updates strictly reversible (snapshot previous cache and roll back + toast on error); never optimistically pretend a payment or irreversible state transition succeeded.

## Verification

- Component tests verify validation messages, server `400` field error mapping, double-submit prevention, filter-resets-page behavior, and delete confirmation cancel vs confirm paths.
