---
name: dotnet-blazor-data-state
description: >-
  Manage data fetching, EF Core circuit safety, prerendering state persistence, error boundaries,
  and cross-component state coordination in Blazor Web Apps (Static SSR, Interactive Server,
  WebAssembly, and Auto render modes).
license: MIT
---

# Blazor Data Access, Prerendering & Component State

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`fetch-and-send-data`, `support-prerendering`, `coordinate-components`, MIT).

## 1. Data Access by Render Mode

| Mode | Required Pattern |
| :--- | :--- |
| **Static SSR** | Inject services or `IDbContextFactory<T>`; add `@attribute [StreamRendering]` so loading skeletons stream immediately while async queries execute. |
| **Interactive Server** | **ALWAYS use `IDbContextFactory<TDbContext>`** (create short-lived `await using var db = await DbFactory.CreateDbContextAsync(ct)`) — never hold a scoped `DbContext` across a long-lived SignalR Circuit. |
| **WebAssembly** | Call typed `HttpClient` registered via `AddHttpClient<TClient>` (no direct DB access or server secrets in `.Client`). |
| **Auto** | Define a shared interface (`IOrderClient`) in a shared project; register DB/service implementation in Server `Program.cs` and `HttpClient` implementation in `.Client/Program.cs`. |

## 2. Prerendering Guard (Prevent Double DB/API Calls & UI Flicker)

Interactive components execute `OnInitializedAsync` **twice** when prerendering is enabled (once during SSR, once after circuit/WASM activation). Persist initial state cleanly:

```csharp
// .NET 10+ declarative attribute (or PersistentComponentState on .NET 8/9):
[PersistentState]
private OrderDtoV1[]? _orders;

protected override async Task OnInitializedAsync()
{
    _orders ??= await OrderClient.GetRecentAsync();
}
```

On .NET 8/9, register `ApplicationState.RegisterOnPersisting(...)` + `ApplicationState.TryTakeFromJson<T>(...)` and dispose the `PersistingComponentStateSubscription` in `Dispose()`.

## 3. Component Coordination & Shared State Scope

| Scope | Mechanism | Rules |
| :--- | :--- | :--- |
| Direct parent → child | `[Parameter]` + `EventCallback<T>` | Default choice; never mutate `[Parameter]` properties directly inside child |
| Subtree (same render mode) | `<CascadingValue Value="..." IsFixed="true">` | Set `IsFixed="true"` for immutable values; note `<CascadingValue>` does **not** cross Static SSR → Interactive boundaries |
| App-wide across render modes | DI `AddCascadingValue(sp => new CascadingValueSource<T>(...))` | Crosses render-mode boundaries cleanly; notify via `NotifyChangedAsync` |
| Mutable circuit/session state | Scoped state service + `event Action? OnChange` | Subscribers MUST unsubscribe in `Dispose()` and call `await InvokeAsync(StateHasChanged)` when notified off-context |

## 4. Error Handling & Cancellation

- Wrap pages or volatile widgets in `<ErrorBoundary>` with recovery (`_errorBoundary?.Recover()` on navigation).
- Note that `ComponentBase` silently swallows `OperationCanceledException` (both component disposal and HTTP timeouts) — surface explicit timeout errors when long API calls fail.

## Verification

- Verify no scoped `DbContext` is injected directly into Interactive Server components, confirm zero double-fetching on prerendered pages, and ensure every event subscription/timer is disposed in `IDisposable`/`IAsyncDisposable`.
