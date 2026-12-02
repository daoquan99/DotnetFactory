---
name: dotnet-wpf
description: >-
  Use this skill when building or refactoring Windows Desktop WPF applications using MVVM
  (CommunityToolkit.Mvvm), DI with Generic Host, Dispatcher/async UI-thread safety, XAML
  ResourceDictionaries, High-DPI scaling, and Windows desktop packaging.
---

# Phát Triển Ứng Dụng Windows Desktop WPF (MVVM)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Với `projectType = wpf`, giữ kiến trúc tách bạch UI vs Nghiệp vụ nhưng **không** ép 8-project Web API hay RabbitMQ Outbox nếu ứng dụng chỉ là desktop cục bộ/client gọi API.

## 1. Kiến trúc Solution & MVVM chuẩn

- Tách tối thiểu 3 tầng rõ ràng:
  - `<App>.Core` (Domain models, Services, Interfaces, Validation — thuần C#, **không** tham chiếu `PresentationFramework`/`WPF`).
  - `<App>.Infrastructure` *(nếu có SQLite/EF Core/HTTP client/File storage)*.
  - `<App>.Wpf` (Views `.xaml`, ViewModels, Converters, Themes/ResourceDictionaries, Composition Root ở `App.xaml.cs`).
  - `<App>.UnitTests` — test toàn bộ ViewModels & Services **không cần mở cửa sổ WPF**.
- **MVVM với `CommunityToolkit.Mvvm`**:
  - Dùng `ObservableObject`, `[ObservableProperty]`, `[RelayCommand]` (ưu tiên `IAsyncRelayCommand` với `IncludeCancelCommand = true` cho tác vụ dài).
  - Giữ code-behind (`*.xaml.cs`) cực mỏng: chỉ gắn `DataContext` hoặc xử lý UI-only behavior (focus, drag-drop, window chrome); **cấm** đặt SQL/HTTP/business logic trong `*.xaml.cs`.
  - Tách điều hướng cửa sổ/dialog ra interface (`INavigationService`, `IDialogService`) để ViewModel test được độc lập.

## 2. DI, Generic Host & Vòng đời Ứng dụng

- Khởi tạo `Host.CreateApplicationBuilder()` trong `App.xaml.cs`: đăng ký Services, `IHttpClientFactory`, Logging, `IDbContextFactory<T>` (nếu có DB local SQLite/SQL Server), ViewModels và Views.
- Gọi `await _host.StartAsync()` trong `OnStartup` và `await _host.StopAsync()` + `_host.Dispose()` trong `OnExit`.
- Bắt ngoại lệ toàn cục ở `DispatcherUnhandledException`, `AppDomain.CurrentDomain.UnhandledException` và `TaskScheduler.UnobservedTaskException` để ghi log sạch + hiển thị thông báo thân thiện thay vì crash im lặng.

## 3. UI Thread Safety, Async & Chống Memory Leak

- **Cấm tuyệt đối `.Result` / `.Wait()`** trên UI thread (gây deadlock `DispatcherSynchronizationContext`).
- Mọi thao tác file/mạng/DB chạy `async`/`await`; chỉ chạm `ObservableCollection` hoặc UI element trên UI thread qua `Dispatcher.InvokeAsync(...)`.
- Truyền `CancellationToken` vào lệnh tải dữ liệu/tìm kiếm; hủy token cũ khi user gõ lại hoặc đóng cửa sổ.
- **Chống Memory Leak WPF**: Hủy đăng ký event, `WeakReferenceMessenger` (thay vì static event giữ sống View), và gọi `Dispose()` cho `CancellationTokenSource`/stream/timer khi đóng Window/View.

## 4. XAML, Themes & High-DPI

- Gom màu sắc, font, spacing, Style/ControlTemplate vào `ResourceDictionary` tập trung (hỗ trợ Light/Dark theme sạch).
- Dùng `Grid`/`DockPanel`/`StackPanel` linh hoạt thay vì cố định `Width`/`Height` tuyệt đối gây cắt chữ ở 125%–200% DPI; khai báo `dpiAwareness = PerMonitorV2` trong `app.manifest`.
- Tận dụng `{Binding ...}` với `d:DataContext` design-time; tránh binding sai tên property gây lỗi âm thầm ở Output window.

## 5. Kiểm chứng & Đóng gói

- `dotnet build` (xác nhận XAML compiler + source generator `CommunityToolkit.Mvvm` sạch lỗi).
- `dotnet test` cho toàn bộ ViewModels & Core Services (happy path, lỗi validation, cancel token, trạng thái `IsBusy`).
- Đóng gói rõ ràng theo nhu cầu phân phối: Self-contained / Single-file, MSIX hoặc Velopack (tuyệt đối không nhúng secret vào `appsettings.json` đóng gói kèm app client!).
