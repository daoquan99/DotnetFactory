---
name: dotnet-blazor-auth-jsinterop
description: >-
  Configure authentication/authorization across Blazor render modes (AuthorizeRouteView,
  Identity static routing, WASM/Auto auth state) and implement safe, batched collocated
  JavaScript interop (.razor.js modules, IAsyncDisposable, DotNetObjectReference).
license: MIT
---

# Blazor Authentication & Safe JavaScript Interop

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`configure-auth`, `use-js-interop`, MIT).

## 1. Authentication & Authorization Across Render Modes

- Register `builder.Services.AddCascadingAuthenticationState()` and `builder.Services.AddAuthorization()` in Server `Program.cs`.
- **Keep Identity/Login pages Static SSR**: `SignInManager` requires `HttpContext` (unavailable on interactive SignalR/WASM circuits). In `App.razor`, disable interactivity on routes that exclude interactive routing:
  ```csharp
  [CascadingParameter] private HttpContext HttpContext { get; set; } = default!;
  private IComponentRenderMode? RenderModeForPage =>
      HttpContext.AcceptsInteractiveRouting() ? InteractiveServer : null;
  ```
- Use `<AuthorizeRouteView>` in `Routes.razor` (redirecting anonymous users to login and showing a clear Forbidden view to authenticated users lacking permission) + `<FocusOnNavigate RouteData="routeData" Selector="h1" />`.
- Protect pages with `@attribute [Authorize(Policy = "...")]` and conditional UI with `<AuthorizeView>` — **AND always re-enforce authorization and `tenancyMode` isolation inside backend services/APIs** (UI hiding is never a security boundary).
- For **WebAssembly / Auto**: persist minimal user claims across prerender to WASM via `PersistentComponentState` (`PersistingRevalidatingAuthenticationStateProvider` on Server + `PersistentAuthenticationStateProvider` on `.Client`); never send secrets or raw tokens into WASM state unnecessarily.

## 2. Collocated JavaScript Interop (`.razor.js` Modules)

- **Always use collocated ES modules** (`MyWidget.razor.js` next to `MyWidget.razor`) imported lazily via `JS.InvokeAsync<IJSObjectReference>("import", "./Components/MyWidget.razor.js")` — **never** pollute `window.*` globals.
- **Lifecycle timing**: Call JS interop **exclusively** in `OnAfterRenderAsync` or user event handlers — never in constructors, `OnInitialized`, or `OnParametersSet` (breaks SSR prerendering).
- **Batch calls in both directions**: Combine consecutive `.NET → JS` or `JS → .NET` calls into one coarse-grained function/payload to minimize SignalR round-trips.
- **Typed `IAsyncDisposable` wrapper & Disconnect Safety**:
  ```csharp
  public async ValueTask DisposeAsync()
  {
      if (_module is not null)
      {
          try { await _module.InvokeVoidAsync("dispose"); await _module.DisposeAsync(); }
          catch (JSDisconnectedException) { /* Circuit already closed */ }
      }
      _dotNetRef?.Dispose();
  }
  ```
- Never render untrusted HTML with `(MarkupString)` without server/DOM sanitization.

## Verification

- Verify static Identity login/logout works cleanly without `HttpContext is null` errors, unauthenticated access redirects properly, and leaving a JS-interop page cleanly disposes modules & `DotNetObjectReference` without console/circuit errors.
