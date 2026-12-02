---
name: dotnet-aspnet-mvc
description: >-
  Use this skill when building or maintaining server-rendered ASP.NET Core MVC web applications
  with thin Controllers, strict ViewModels, Razor Views, TagHelpers, ViewComponents, Antiforgery
  and XSS protection, PRG flows, and WebApplicationFactory HTML/integration tests.
---

# Phát Triển Web ASP.NET Core MVC (Razor Views)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và xác định đúng `tenancyMode` của dự án (nhiều hệ thống MVC nội bộ/B2C là `single-tenant` hoặc `user-scoped`, không tự thêm `WorkspaceId`/`TenantId` nếu không yêu cầu).

## 1. Controller mỏng & Tách Biệt ViewModel

- **Cấm truyền EF Core Entity thẳng ra Razor View hoặc nhận Entity làm tham số `[HttpPost]`** (phòng chống lỗi Over-Posting / Mass Assignment). Luôn dùng InputModel / ViewModel chuyên biệt (`CreateOrderViewModel`, `OrderListItemViewModel`).
- Controller chỉ làm 4 việc: kiểm tra `ModelState` / bind input → gọi Application Service / MediatR → map kết quả sang ViewModel → trả `View(...)` / `RedirectToAction(...)` / status code phù hợp.
- Tách UI tái sử dụng thành **ViewComponents** (có logic/data riêng), **Partial Views** hoặc **TagHelpers** — tránh nhồi logic phức tạp vào file `.cshtml`.

## 2. Bảo Mật Web MVC (Antiforgery, XSS, Auth)

- **Chống CSRF**: Đăng ký `AutoValidateAntiforgeryTokenAttribute` toàn cục (hoặc gắn `[ValidateAntiForgeryToken]` trên mọi `[HttpPost]`/`PUT`/`DELETE` action) và giữ `@Html.AntiForgeryToken()` / `<form asp-action="...">`.
- **Chống XSS**: Luôn dùng `@Model.Prop` (Razor tự HTML-encode). **Cấm `@Html.Raw(...)`** cho bất kỳ dữ liệu nào xuất phát từ người dùng hoặc DB chưa được sanitize bằng thư viện chuẩn.
- **Auth & Access Control**: Gắn `[Authorize]` (và Policy/Permission) ở Controller/Action, xác minh lại quyền sở hữu (`user-scoped`) hoặc `<TenantKey>` (`multi-tenant`) trong Service/Handler — không tin `HiddenFor` input chứa `UserId`/`Role`/`Price`/`TenantId` từ form gửi lên!
- Cookie Auth cấu hình `HttpOnly = true`, `SecurePolicy = CookieSecurePolicy.Always` (prod), `SameSite = Lax`/`Strict`, kết hợp `SecurityStamp` khi đổi mật khẩu/thu hồi quyền.

## 3. Luồng UX & Responsive Chuẩn Web

- Áp dụng **PRG (Post-Redirect-Get)** sau mỗi thao tác tạo/sửa/xóa thành công (dùng `TempData` cho thông báo flash) để người dùng bấm F5 không bị gửi trùng form.
- Thiết kế giao diện Razor (Bootstrap / Tailwind / CSS) **responsive desktop + mobile (320px–390px)**: bảng dữ liệu có wrapper cuộn ngang hoặc card layout trên mobile, form giữ nguyên dữ liệu nhập khi validation fail.
- Phân trang có giới hạn `MaxPageSize`, sort ổn định và đặt `asp-append-version="true"` cho static CSS/JS để chống lỗi cache trình duyệt.

## 4. Kiểm chứng

- Build + `UnitTests` cho Services, Validators, Mapping ViewModel.
- `WebApplicationFactory` integration tests kiểm tra thật: anonymous (`302` redirect login / `401`), sai quyền/IDOR (`403`/`404`), thiếu Antiforgery token (`400`), lỗi validation trả lại View kèm lỗi, và happy path PRG (`302` Redirect).
- Khi thay đổi giao diện lớn, có thể gọi thêm On-demand `e2e-browser-tester` chạy Playwright kiểm tra desktop & mobile.
