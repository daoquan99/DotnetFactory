---
name: dotnet-winforms
description: >-
  Use this skill when building or modernizing Windows Forms (WinForms) desktop applications using
  MVP/MVVM-lite separation, Designer-safe Form files, DI, UI-thread Invoke safety, High-DPI
  PerMonitorV2, GDI resource disposal, and desktop distribution.
---

# Phát Triển & Hiện Đại Hóa Ứng Dụng WinForms (.NET)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Với `projectType = winforms`, mục tiêu số 1 là **chống "God-Form"** (nhồi SQL, HTTP, nghiệp vụ vào `Form1.cs`) và **giữ nguyên khả năng mở Visual Studio Form Designer**.

## 1. Kiến trúc Tách Logic khỏi Form (MVP / MVVM-lite)

- Tách tối thiểu:
  - `<App>.Core` (Domain, Services, Validation, DTOs — thuần C#, không tham chiếu `System.Windows.Forms`).
  - `<App>.WinForms` (Forms/UserControls, Presenters hoặc ViewModels, `Program.cs` Composition Root).
  - `<App>.UnitTests` — test toàn bộ Presenters/ViewModels/Services không cần hiển thị Form thật.
- Chọn 1 trong 2 mẫu gọn nhẹ:
  - **MVP (Passive View)**: Form implement interface `I<Screen>View` (expose property + event), `Presenter` điều phối gọi service và cập nhật lại View → dễ unit test 100%.
  - **MVVM-lite (.NET 8+)**: Dùng `BindingSource` + `DataBindings` + `INotifyPropertyChanged` / `CommunityToolkit.Mvvm` (`Command` trên `Button` có sẵn từ .NET 7/8+).
- **Bảo vệ Visual Studio Designer (Non-Negotiable Designer Serialization Contract — chuẩn `dotnet/skills` MIT)**:
  - Coi `InitializeComponent()` trong `*.Designer.cs` là **định dạng serialization**, không phải code nghiệp vụ: **cấm** thêm `if`/`for`/`try`/`await`/lambda/local variable vào `Controls.Add(...)` hay sửa cú pháp sinh sẵn.
  - Mọi control/component phải là field cấp class, nối event bằng named handler ở file partial chính; cân bằng tuyệt đối cặp `BeginInit`/`EndInit` và `SuspendLayout`/`ResumeLayout`; giữ đường dẫn constructor không tham số dùng được ở design-time (không khởi tạo DB/service thật khi Designer load).
  - Các component như `Timer`, `BindingSource`, `ImageList` phải gắn vào `components` (`IContainer`) để tự giải phóng cùng Form; danh sách data-bound dùng **`BindingList<T>`** (không dùng `ObservableCollection<T>` làm `DataSource` WinForms).
  - Tách logic async sang method trả về `Task` (test được) rồi để `async void` handler chỉ làm `try { await RefreshAsync(); } ... finally { ReEnableUi(); }`.

## 2. DI, UI Thread & Async Safety

- Cấu hình `Host.CreateApplicationBuilder()` hoặc `ServiceCollection` trong `Program.cs`; mở Form con qua `IFormFactory` / DI scope (tránh static singleton giữ `DbContext` sống mãi).
- **Cấm `.Result` / `.Wait()`** trong event handler (treo cứng UI / deadlock). Khi viết `async void btnSave_Click(...)`, **bắt buộc** bọc `try { ... } catch (Exception ex) { ... } finally { ReEnableUi(); }` vì ngoại lệ thoát khỏi `async void` sẽ làm sập toàn tiến trình!
- Cập nhật Control từ background thread an toàn: kiểm tra `!IsDisposed && IsHandleCreated`, dùng `InvokeRequired` + `BeginInvoke(...)` (hoặc `InvokeAsync(...)` trên .NET 9+).
- Bắt ngoại lệ toàn cục qua `Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException)`, `Application.ThreadException` và `AppDomain.CurrentDomain.UnhandledException`.

## 3. Tài Nguyên GDI, High-DPI & Bố Cục

- **Chống leak GDI Handles (lỗi kinh điển WinForms)**: Mọi `Bitmap`, `Image`, `Font`, `Pen`, `Brush`, `Graphics`, `Icon` tự tạo phải nằm trong `using` hoặc giải phóng trong `Dispose(bool disposing)`. Hủy đăng ký event của service sống lâu hơn Form khi Form đóng (`FormClosed`).
- **High-DPI**: Gọi `ApplicationConfiguration.Initialize()` (hoặc `Application.SetHighDpiMode(HighDpiMode.PerMonitorV2)`), đặt `AutoScaleMode = AutoScaleMode.Dpi`.
- **Layout linh hoạt**: Dùng `TableLayoutPanel`, `FlowLayoutPanel`, `SplitContainer`, `Dock`/`Anchor` để không bị chồng chữ hoặc tràn nút khi đổi kích thước cửa sổ hay scale 150%.

## 4. Kiểm chứng & Đóng gói

- `dotnet build` kiểm tra biên dịch sạch cả `*.Designer.cs` và `.resx`.
- `dotnet test` cho Presenter/ViewModel/Core Services (kiểm tra logic, validation, xử lý lỗi không crash).
- Đóng gói Single-file / Self-contained / MSIX / Velopack / ClickOnce; không để connection string quản trị hay secret nội bộ nhạy cảm trong máy client cuối.
