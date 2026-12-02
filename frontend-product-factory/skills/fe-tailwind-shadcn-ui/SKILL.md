---
name: fe-tailwind-shadcn-ui
description: >-
  Build consistent design systems and accessible UI with Tailwind CSS v4 and shadcn/ui
  (Radix UI or Base UI). Enforces semantic tokens, clean composition, FieldGroup form validation,
  icon conventions, and zero raw color overrides.
license: MIT
---

# Tailwind CSS v4 & shadcn/ui Component Composition

> Adapted from [shadcn-ui/ui](https://github.com/shadcn-ui/ui) (`skills/shadcn`, MIT) and modern Tailwind CSS v4 practices.

## 1. Project Context & Semantic Styling Rules

- Inspect `components.json` (or run `npx shadcn@latest info --json` when present) to confirm `aliases`, `isRSC`, `tailwindVersion` (`v4` `@theme inline` vs `v3` config), `base` (`radix` vs `base`), and `iconLibrary` before writing component code.
- **Use semantic tokens exclusively**: `bg-background`, `bg-primary`, `text-muted-foreground`, `border-border` — **never** hardcode raw utility colors like `bg-blue-500` or scatter manual `dark:` overrides when semantic tokens handle dark mode cleanly.
- **Clean modern Tailwind utilities**:
  - Prefer `flex flex-col gap-4` over `space-y-4` and `flex gap-2` over `space-x-2`.
  - Prefer `size-10` over `w-10 h-10`; `truncate` over `overflow-hidden text-ellipsis whitespace-nowrap`.
  - Merge conditional classes cleanly with `cn(...)` (`clsx` + `tailwind-merge`); use `cva` (`class-variance-authority`) for component variants.
  - Never hardcode arbitrary `z-[9999]` on dialogs/popovers — let overlay primitives manage stacking context.

## 2. Accessible Component Composition Rules

- **Compose existing primitives before hand-rolling styled `<div>`s**:
  - Callouts → `Alert` • Status pills → `Badge` • Dividers → `Separator` • Loading → `Skeleton` • Empty states → `Empty` • Overlays → `Dialog` / `Sheet` / `Drawer` / `AlertDialog`.
- **Mandatory Accessibility Parts**:
  - Every `Dialog`, `Sheet`, and `Drawer` **must** include a `DialogTitle` / `SheetTitle` / `DrawerTitle` (add `className="sr-only"` if visually hidden).
  - Every `Avatar` includes `AvatarFallback`; every `SelectItem` / `DropdownMenuItem` / `CommandItem` sits inside its corresponding `*Group`; `TabsTrigger` sits inside `TabsList`.
  - Use full `Card` structure (`CardHeader` / `CardTitle` / `CardDescription` / `CardContent` / `CardFooter`) instead of dumping everything into `CardContent`.
- **Base UI vs Radix UI Triggers**: Use `asChild` on Radix-based shadcn projects, or `render` prop on Base UI projects (verify `base` in `components.json`!).

## 3. Forms & Icons Hygiene

- **Forms**: Structure fields cleanly (`FieldGroup` + `Field` + `FieldLabel` + `FieldDescription`, or accessible `label` + `aria-describedby`), setting `data-invalid` on the field wrapper and `aria-invalid` on the input control; group related checkboxes/radios inside `<fieldset>` + `<legend>` (`FieldSet`/`FieldLegend`).
- **Icons inside Buttons**: Mark icons with `data-icon="inline-start"` / `data-icon="inline-end"` without overriding component-managed icon sizes; disable buttons and render an inline `Spinner` while pending.

## Verification

- `typecheck` + `build` confirm zero purged/missing Tailwind classes; test both light and dark modes and inspect modal/form accessibility via Testing Library (`getByRole`, `getByLabelText`).
