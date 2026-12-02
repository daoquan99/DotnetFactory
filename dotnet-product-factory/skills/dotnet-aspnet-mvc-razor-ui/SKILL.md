---
name: dotnet-aspnet-mvc-razor-ui
description: >-
  Craft clean server-rendered ASP.NET Core MVC and Razor Pages UI using Layouts, Sections,
  ViewComponents, custom TagHelpers, Partial Views, progressive enhancement (HTMX/Alpine.js),
  unobtrusive validation, and responsive desktop/mobile layouts.
license: MIT
---

# ASP.NET Core MVC Razor UI, ViewComponents, TagHelpers & HTMX

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [dotnet-aspnet-mvc](../dotnet-aspnet-mvc/SKILL.md).

## 1. Modular Razor Architecture (No Logic Soup in `.cshtml`)

- **Layouts & Sections**: Keep `_Layout.cshtml` clean with `@RenderBody()`, optional `@await RenderSectionAsync("Styles", required: false)` and `@await RenderSectionAsync("Scripts", required: false)`.
- **Partial Views vs ViewComponents**:
  - Use **Partial Views** (`<partial name="_OrderRow" model="item" />`) for pure presentation slices that receive all data from the parent ViewModel.
  - Use **ViewComponents** (`InvokeAsync`) whenever a reusable widget (navigation menu, cart badge, notification summary, recent activity) needs DI services or async data loading — never inject `DbContext` directly inside `.cshtml` with `@inject`!
- **Custom TagHelpers**: Extract repetitive HTML wrappers (pagination links, active nav highlight, status badges, accessible form field groups) into strongly-typed `TagHelper` classes (`[HtmlTargetElement(...)]`) instead of fragile `@helper` blocks.

## 2. Forms, Validation & Progressive Enhancement (HTMX)

- Keep server validation (`ModelState` + FluentValidation/DataAnnotations) authoritative; pair with unobtrusive client validation (`asp-validation-for`, `asp-validation-summary`) for instant feedback while preserving form values on `400`/invalid POST.
- **Progressive Enhancement with HTMX** *(when interactive search/modals/inline edits are desired without building a full SPA)*:
  - Detect `Request.Headers.ContainsKey("HX-Request")` to return `PartialView(...)` for HTMX swaps vs full `View(...)` for direct browser navigation / deep links.
  - Always propagate the ASP.NET Antiforgery token on HTMX `POST`/`PUT`/`DELETE` via `hx-headers` or a global `htmx:configRequest` listener reading the antiforgery token meta tag.
  - Use `HX-Trigger` response headers to refresh sibling badges/toasts cleanly after mutations.

## 3. Assets, Responsive Tables & Accessibility

- Use `asp-append-version="true"` on local `<link>`/`<script>` tags for cache-busting; avoid inline `<script>` / `onclick="..."` handlers so strict Content Security Policy (CSP) works cleanly.
- Build semantic HTML (`<label asp-for="...">`, `<button type="submit">`, proper heading order) and responsive desktop/mobile layouts (`320px–390px`, scrollable tables or mobile card views, touch targets >= `40×44px`).

## Verification

- Verify `dotnet build` catches Razor compile errors (enable Razor compilation checks), unit test ViewComponents & TagHelpers directly, and verify rendered HTML markup via `WebApplicationFactory` integration tests.
