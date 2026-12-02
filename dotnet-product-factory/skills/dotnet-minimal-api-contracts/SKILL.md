---
name: dotnet-minimal-api-contracts
description: >-
  Use this skill when designing, modifying, or auditing Minimal API endpoints, request/response
  DTOs, Result-to-ProblemDetails error mapping, auth/CSRF policies, and backward compatibility.
---

# Minimal API & Contract Thiết Kế

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Đảm bảo endpoint đăng ký thật, HTTP semantics chuẩn và không làm gãy client âm thầm.

## Quy trình chuẩn

1. **Chốt hợp đồng trước khi sửa code**:
   - Xác định method + route khớp `tenancyMode` của dự án: `/api/v1/<resources>` (Single-Tenant / User-Scoped / Service) **hoặc** `/api/v1/<tenants>/{tenantId:guid}/<resources>` (chỉ khi Multi-Tenant), cùng request model, principal, permission, response DTO (`*DtoV1`) và mã lỗi.
   - Đọc `DependencyInjection.cs` của module Presentation để kiểm tra endpoint **thực sự được đăng ký** (`services.AddSingleton<IEndpoint, X>()`), tránh sửa nhầm file dead code hoặc đăng ký trùng route.
2. **Ranh giới Presentation**:
   - Endpoint chỉ bind route/query/body, gọi `ISender.Send(...)` và chuyển `Result` qua `result.ToProblemDetails()`.
   - Tuyệt đối không đặt logic nghiệp vụ, `DbContext`, hay SQL trực tiếp trong endpoint hoặc `Program.cs`.
   - Không tin `UserId`, `Role`, `Permission` (và `<TenantKey>` nếu là Multi-Tenant) từ request body; luôn đối chiếu từ authenticated principal và DB.
3. **Bảo mật HTTP**:
   - Phân biệt auth bằng Cookie (bắt buộc `[Authorize]` + CSRF `X-XSRF-TOKEN` cho `POST/PUT/PATCH/DELETE` + CORS allowlist) với Bearer/Scoped token.
   - Gắn rate-limiting policy phù hợp cho auth, ingest, preview hoặc endpoint tốn tài nguyên AI/IO.
   - Error detail & OpenAPI schema/examples tuyệt đối không rò exception stacktrace, connection string, token hay password hash.
4. **Pagination, Filtering & Compatibility**:
   - Áp filter (status, keyword, và owner/tenant scope theo `tenancyMode`) cùng sort ổn định (thêm tie-breaker `Id` khi timestamp trùng) **trước** `Skip`/`Take` và đếm `TotalCount` trên cùng tập đã lọc.
   - Nếu đổi contract hiện có: giữ tương thích ngược (additive fields) hoặc nâng version (`/v2`, `*DtoV2`) và lập bảng `Old -> New` cho client cập nhật đồng bộ.

## Kiểm chứng

1. Build project `.Presentation` và Host `Api`.
2. Kiểm tra route trùng và endpoint chưa đăng ký trong `Add<Module>Presentation()`.
3. Nếu có `WebApplicationFactory` integration test: test đủ 4 trường hợp — anonymous (`401`), sai quyền / sai owner / sai tenant (`403`/`404` đúng contract), request lỗi validation (`400`), happy path (`200`/`201`/`204`).
