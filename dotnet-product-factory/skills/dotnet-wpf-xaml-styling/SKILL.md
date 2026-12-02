---
name: dotnet-wpf-xaml-styling
description: >-
  Design maintainable WPF XAML views, Data Binding pipelines, Value Converters, DataTemplates,
  ResourceDictionary Light/Dark theming, ControlTemplates, and virtualized DataGrid/ListView
  screens without binding errors or UI thread freezes.
license: MIT
---

# WPF XAML Data Binding, Styling, Theming & Virtualization

> Adapted from [managedcode/dotnet-skills](https://github.com/managedcode/dotnet-skills) (`wpf`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [dotnet-wpf](../dotnet-wpf/SKILL.md).

## 1. Data Binding & Design-Time Safety

- Declare design-time context on every View so IntelliSense & XAML tooling verify property paths early:
  ```xml
  xmlns:d="http://schemas.microsoft.com/expression/blend/2008"
  xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"
  mc:Ignorable="d"
  d:DataContext="{d:DesignInstance Type=vm:OrdersViewModel, IsDesignTimeCreatable=False}"
  ```
- Pick explicit binding options:
  - `UpdateSourceTrigger=PropertyChanged` for instant search/validation boxes (default `LostFocus` for standard `TextBox`).
  - `Mode=OneTime` for immutable labels/captions (reduces binding listener overhead).
  - `FallbackValue` / `TargetNullValue` for graceful empty/loading display.
  - `ValidatesOnNotifyDataErrors=True` when binding to `ObservableValidator`.
- Keep `IValueConverter` / `IMultiValueConverter` pure, stateless, and unit-tested (never execute I/O or DB queries inside a converter).

## 2. ResourceDictionaries, Styles & Runtime Theming

- Organize resources cleanly in `Resources/` (`Colors.Light.xaml`, `Colors.Dark.xaml`, `Typography.xaml`, `Controls.xaml`) and merge in `App.xaml`.
- **`StaticResource` vs `DynamicResource`**:
  - Use `StaticResource` for fixed spacing/geometry/converters (faster lookup).
  - Use **`DynamicResource`** for theme brushes (`Background`, `Foreground`, `BorderBrush`) when supporting runtime Light/Dark theme switching!
- Use `BasedOn="{StaticResource {x:Type Button}}"` to extend base styles cleanly instead of duplicating whole `ControlTemplate`s.
- Use `DataTemplate` (and `DataTemplateSelector` for polymorphic ViewModels) so navigation views resolve declaratively without switch-case UI code in code-behind.

## 3. Large Lists, `DataGrid` Performance & Layout Hygiene

- **Never put a `ListView` / `DataGrid` inside a `<ScrollViewer>` or `<StackPanel>`** — that gives infinite height and **disables UI virtualization**, freezing the app on thousands of rows! Place lists inside a `Grid` row with `Height="*"` and keep `VirtualizingPanel.IsVirtualizing="True"` + `VirtualizingPanel.VirtualizationMode="Recycling"`.
- Set `AutoGenerateColumns="False"` on `DataGrid` and bind explicit typed columns; use `EnableRowVirtualization="True"` and `EnableColumnVirtualization="True"`.
- Avoid hardcoded pixel `Width`/`Height` on text containers — let `Grid` (`Auto` / `*`), `MinWidth`, and `Padding` adapt to High-DPI (`125%–200%`) and localized strings.

## Verification

- `dotnet build` catches XAML BAML compile errors; check Visual Studio / Debug Output for **zero** `System.Windows.Data Error: 40` binding path errors when running the UI.
- Unit test `IValueConverter`, `DataTemplateSelector`, and ViewModels independently.
