---
name: dotnet-blazor-testing
description: >-
  Test Blazor components and full interactive workflows using bUnit (fast in-memory component tests)
  and Playwright for Blazor (Server/WASM hydration readiness, #blazor-error-ui checks, SPA
  navigation, auth flows, and desktop/mobile responsive verification).
license: MIT
---

# Blazor Testing with bUnit & Playwright

> Adapted from [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) (`playwright-blazor`, MIT) and bUnit best practices.

Combine **bUnit** (fast deterministic component tests in CI) with **Playwright** (real browser verification for SignalR, WASM, JS interop, and responsive layouts).

## 1. Fast Component Unit Tests with bUnit

- Inherit test classes from `BunitContext` (or `TestContext` in bUnit v1), register mocked services via `Services.AddSingleton<IOrderClient>(mock)`, and test:
  - Initial loading state, success render, empty state, and error state (`ErrorBoundary` / error message).
  - Form submission and validation (`Find("form").Submit()`, `Change(...)`), asserting exact validation feedback and invoked service commands.
  - Authorization branches via `this.AddTestAuthorization()` (`SetAuthorized("alice")`, `SetPolicies(...)`, `SetNotAuthorized()`).
  - JS interop calls via `JSInterop.SetupModule("./Components/Chart.razor.js")` + verifying `InvokeAsync` arguments without launching a browser.
- Query by semantic roles/labels/test IDs (`data-testid`) rather than brittle CSS utility classes.

## 2. Playwright E2E Rules Specific to Blazor

1. **NEVER wait for `WaitUntilState.NetworkIdle` on Blazor Server**: The persistent SignalR WebSocket connection means network idle can hang or misbehave. Wait for visible interactive DOM markers instead (`await Expect(page.GetByRole(AriaRole.Heading, ...)).ToBeVisibleAsync()`).
2. **Wait for interactivity after SSR prerender**: On prerendered pages, HTML renders before the SignalR circuit or WASM runtime attaches event handlers — ensure interactive readiness (e.g., an enabled control or interactive marker) before clicking buttons.
3. **Assert `#blazor-error-ui` is never visible**: Blazor surfaces unhandled circuit/WASM exceptions inside `#blazor-error-ui` without always changing the HTTP status code. Add a post-step check verifying `#blazor-error-ui` remains hidden and console `pageerror` count is `0`.
4. **In-app navigation has no full page reload**: After clicking a `<NavLink>`, wait for the target heading/URL (`await Expect(page).ToHaveURLAsync(...)`), not `WaitForLoadStateAsync`.
5. **Run Desktop (`1280×800`) + Mobile (`390×844`)** viewports and assert zero horizontal overflow (`scrollWidth <= innerWidth`).
6. **Combine with Aspire or `WebApplicationFactory`**: Discover dynamic server URLs via fixture rather than hardcoding `localhost:5001`.

## Verification

- Run `dotnet test` for bUnit component tests (no browser required).
- Run Playwright tests when browsers/app host are available (`playwright install --with-deps`); report `Not run (no Playwright/runtime)` honestly if unavailable.
