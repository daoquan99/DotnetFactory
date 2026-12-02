---
name: dotnet-blazor
description: >-
  Use this skill when building or maintaining ASP.NET Core Blazor applications (Static SSR,
  Interactive Server, WebAssembly, or Auto) with proper Render Mode selection, IDbContextFactory
  circuit safety, prerendering state persistence, JS interop lifecycle, auth, and bUnit/E2E tests.
---

# Phát Triển Web ASP.NET Core Blazor (.NET 8/9/10+)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và xác định rõ `tenancyMode` cùng **Render Mode** của từng nhóm trang ngay từ Pha 1.

## 1. Chọn Đúng Render Mode & Ranh Giới Client/Server

- **Static SSR** *(mặc định cho trang tĩnh/landing/form đơn giản)*: Nhẹ, không mở SignalR circuit, SEO tốt (`[SupplyParameterFromForm]` + `EditForm` + Antiforgery).
- **Interactive Server**: Mở SignalR circuit trên server — hợp cho app nội bộ/dashboard realtime, cần quản lý bộ nhớ circuit chặt chẽ.
- **Interactive WebAssembly (WASM)** / **Interactive Auto**: Code trong project `*.Client` được tải toàn bộ xuống trình duyệt → **tuyệt đối không** đặt secret, connection string, EF Core `DbContext` hay logic phân quyền nhạy cảm trong `*.Client`; mọi thao tác dữ liệu phải gọi qua HTTP API có xác thực phía server.

## 2. Bẫy `DbContext` & Vòng Đời Circuit (Rất Quan Trọng Trên Blazor Server)

- Trong Blazor Server, DI lifetime `Scoped` sống suốt **cả SignalR Circuit** (có thể hàng giờ), còn EF Core `DbContext` **không thread-safe** và sẽ phình change tracker!
- **Quy tắc bắt buộc**: Đăng ký `AddDbContextFactory<TDbContext>(...)` và tạo `DbContext` ngắn hạn cho từng thao tác (`await using var db = await DbFactory.CreateDbContextAsync(ct);`) — hoặc gọi qua Application Service/Handler tự mở DI scope ngắn hạn. Cấm giữ 1 `DbContext` inject trực tiếp sống xuyên suốt Component.
- **Prerendering**: `OnInitializedAsync` có thể chạy **2 lần** (lần 1 SSR, lần 2 Interactive). Dùng `PersistentComponentState` (`RegisterOnPersisting` / `TryTakeFromJson`) để không gọi DB/API lặp 2 lần và tránh nháy UI.

## 3. Component Hygiene, JS Interop & Chống Memory Leak

- Tách file code-behind (`MyPage.razor` + `MyPage.razor.cs`) khi logic vượt quá ~40 dòng; chia nhỏ component theo trách nhiệm, truyền `EventCallback` rõ ràng.
- **JS Interop**: Chỉ gọi `IJSRuntime` trong `OnAfterRenderAsync` (hoặc event handler sau render), không gọi trong `OnInitializedAsync` khi prerender; luôn bắt `JSDisconnectedException` / `TaskCanceledException` khi người dùng đóng tab đột ngột.
- **Giải phóng tài nguyên**: Component đăng ký event, `PeriodicTimer`, `CancellationTokenSource` hoặc `DotNetObjectReference<T>` **bắt buộc** triển khai `IDisposable` / `IAsyncDisposable` để dọn sạch khi rời trang (tránh leak RAM trên server Blazor).

## 4. Bảo Mật, Validation & Responsive UI

- Kết hợp `[Authorize]` / `<AuthorizeView>` + `AuthenticationStateProvider` trên UI **VÀ** kiểm tra quyền lại tại tầng Service/API (ẩn nút trên UI không thay thế bảo mật phía server!).
- Dùng `EditForm` + `DataAnnotationsValidator` / FluentValidation; chống XSS bằng Razor encoding (cấm `(MarkupString)` với dữ liệu người dùng chưa sanitize).
- Thiết kế responsive chuẩn cho cả desktop và mobile (`320px–390px`).

## 5. Kiểm chứng

- Build sạch cả Server lẫn `.Client` (nếu có WASM/Auto).
- **bUnit** component tests cho render state, form validation, `EventCallback`, trạng thái `AuthorizeView` và `UnitTests` cho Services.
- Với luồng tương tác thực tế / SignalR / responsive, chạy Playwright E2E (hoặc gọi On-demand `e2e-browser-tester`).
