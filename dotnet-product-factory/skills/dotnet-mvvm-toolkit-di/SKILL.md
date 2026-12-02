---
name: dotnet-mvvm-toolkit-di
description: >-
  Author clean ViewModels and Dependency Injection composition roots using CommunityToolkit.Mvvm
  8.x Roslyn source generators ([ObservableProperty], [RelayCommand], ObservableValidator,
  WeakReferenceMessenger) and Microsoft.Extensions.Hosting across WPF, WinForms, and XAML apps.
license: MIT
---

# CommunityToolkit.Mvvm & Desktop Dependency Injection

> Adapted from [github/awesome-copilot](https://github.com/github/awesome-copilot) (`mvvm-toolkit` & `mvvm-toolkit-di`, MIT).

## 1. `CommunityToolkit.Mvvm` 8.x Source Generators

- **Universal rule**: Every ViewModel using `[ObservableProperty]` or `[RelayCommand]` (and any enclosing nested type) **MUST be declared `partial`** (otherwise `MVVMTK0008` / `MVVMTK0042`).
- Choose the narrowest base class:
  - `ObservableObject` — standard ViewModels.
  - `ObservableValidator` — input forms using DataAnnotations + `[NotifyDataErrorInfo]`.
  - `ObservableRecipient` — ViewModels subscribing via `IMessenger` (remember to toggle `IsActive = true` on load and `IsActive = false` on unload!).

| Attribute | Effect |
| :--- | :--- |
| `[ObservableProperty]` | Generates public `INotifyPropertyChanged` property + zero-cost `partial void OnXxxChanging/Changed` hooks |
| `[NotifyPropertyChangedFor(nameof(FullName))]` | Notifies computed properties when backing field changes |
| `[NotifyCanExecuteChangedFor(nameof(SaveCommand))]` | Re-evaluates command enabled state automatically |
| `[RelayCommand(CanExecute = nameof(CanSave))]` | Generates lazy `IRelayCommand` / `IAsyncRelayCommand` (`LoadAsync` → `LoadCommand`) |
| `[RelayCommand(IncludeCancelCommand = true)]` | Also generates `LoadCancelCommand` wired to the method's `CancellationToken` |
| `[property: JsonIgnore]` | Forwards attributes onto the generated public property |

- **Allocation-free model wrapping**: `set => SetProperty(model.Name, value, model, static (m, n) => m.Name = n);` (use `static` lambda).
- **Decoupled pub/sub**: Inject `IMessenger` (`WeakReferenceMessenger.Default`) rather than static C# events that leak closed Windows/Forms.

## 2. Generic Host Composition Root & Lifetimes

```csharp
var host = Host.CreateApplicationBuilder();
host.Services.AddSingleton<IMessenger>(WeakReferenceMessenger.Default);
host.Services.AddSingleton<INavigationService, NavigationService>();
host.Services.AddSingleton<ShellViewModel>();          // Long-lived shell
host.Services.AddTransient<OrderEditorViewModel>();    // Fresh per dialog/tab
host.Services.AddTransient<OrderEditorWindow>();
```

- **Prefer constructor injection everywhere** — avoid the `Ioc.Default.GetService<T>()` service-locator anti-pattern inside ViewModels.
- **Scoped services (`DbContext`) in Desktop apps**: Never inject a scoped `DbContext` directly into a Singleton ViewModel! Use `IDbContextFactory<TDbContext>` or `IServiceScopeFactory` (`using var scope = _scopeFactory.CreateScope();`) per operation/window.
- **Host lifecycle**: Call `await _host.StartAsync()` on app startup and `await _host.StopAsync()` + `_host.Dispose()` on app exit.

## Verification

- Unit test ViewModels directly without spinning up WPF/WinForms windows: assert `PropertyChanged` events, `CanExecute` transitions, `IncludeCancelCommand` cancellation, validation errors (`HasErrors`), and `IMessenger` broadcasts.
