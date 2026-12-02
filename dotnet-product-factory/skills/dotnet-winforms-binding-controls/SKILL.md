---
name: dotnet-winforms-binding-controls
description: >-
  Build responsive, leak-free WinForms UI controls, DataGridView screens, classic BindingSource /
  modern Command data binding, custom UserControl CodeDOM serialization, dialogs, High-DPI layouts,
  and accessible keyboard navigation.
license: MIT
---

# WinForms Controls, Data Binding, DataGridView & Custom Serialization

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-winforms/winforms-expert`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [dotnet-winforms](../dotnet-winforms/SKILL.md).

## 1. Data Binding: Classic & Modern (.NET 8+)

- **Lists**: Always bind WinForms grids/combos to **`BindingList<T>`** (or a `BindingSource` wrapping it) — **`ObservableCollection<T>` does NOT raise WinForms `IBindingList` updates!**
- **Single objects**: Implement `INotifyPropertyChanged` on bound models/presenters; put display/parse formatting in `Binding.Format` and `Binding.Parse` events (never inside `*.Designer.cs`).
- **Modern WinForms MVVM (.NET 8+)**: Verify project TFM first — when targeting `.NET 8+`, you can use `Control.DataContext`, `ButtonBase.Command`, `ToolStripItem.Command`, and `CommandParameter` paired with `CommunityToolkit.Mvvm`!

## 2. `DataGridView` Performance & Flicker Prevention

- Enable double buffering (`typeof(DataGridView).GetProperty("DoubleBuffered", ...)` or a thin subclass setting `DoubleBuffered = true`) to eliminate scroll flicker.
- Wrap bulk data loads with `grid.SuspendLayout()` / `bindingSource.RaiseListChangedEvents = false` ... `ResetBindings(false)` / `grid.ResumeLayout()`.
- Disable expensive `AutoSizeColumnsMode = AllCells` on large datasets (> 1,000 rows); use `DisplayedCells` or explicit column widths, and enable **`VirtualMode = true`** for huge datasets (10k+ rows).
- Always set `AutoGenerateColumns = false` and define explicit columns with `DataPropertyName`.

## 3. Custom `UserControl` CodeDOM Serialization Policy

Every `public` property on a custom `Control` / `Component` MUST declare an explicit designer serialization policy (`using System.ComponentModel;`):

| Policy | Attribute | Use Case |
| :--- | :--- | :--- |
| Serialize only if non-default | `[DefaultValue(...)]` or `ShouldSerializeX()` / `ResetX()` | Properties with a matching initial value (align initializer directly with `[DefaultValue]`) |
| Never serialize | `[DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]` | Runtime-only, service, or computed state |
| Serialize nested content | `[DesignerSerializationVisibility(DesignerSerializationVisibility.Content)]` | Owned mutable nested objects/collections edited in Property Grid |

## 4. Dialogs, High-DPI Layout Chains & Accessibility

- **Dialogs**: Always configure `AcceptButton`, `CancelButton`, and `DialogResult`; validate the **whole form on Submit** (never trap users inside a TextBox by setting `e.Cancel = true` on every `Validating` event), and dispose modal forms with `using var dlg = ...`.
- **Responsive High-DPI**: Use `TableLayoutPanel` (`AutoSize` for labels/captions, `Percent` for expandable content) + `FlowLayoutPanel` + `SplitContainer`. Audit the **entire parent chain** — one fixed-height `Panel` or `GroupBox` inside an `AutoSize` row will still clip text at 150% DPI!
- **Accessibility & Dark Mode**: Keep logical `TabIndex`, set `AccessibleName`/`AccessibleDescription` on icon-only controls, and prefer system colors (or test custom owner-drawn contrast explicitly across light/dark themes).

## Verification

- Inspect `*.Designer.cs` diff for serialization cleanliness, build cleanly, unit test Presenter/ViewModel + `BindingList` updates, and report explicitly whether **Runtime UI** and **Visual Studio Designer round-trip** were executed or `Not run`.
