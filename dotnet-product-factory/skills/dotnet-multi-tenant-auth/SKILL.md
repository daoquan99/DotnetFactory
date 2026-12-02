---
name: dotnet-multi-tenant-auth
description: >-
  Use this skill when implementing or auditing authentication, sessions, RBAC permissions,
  owner-scoped (IDOR) guards, or multi-tenant workspace/organization isolation across any tenancyMode.
---

# Auth, RBAC & Phạm Vi Cô Lập Dữ Liệu (Flexible Tenancy)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và xác định `tenancyMode` của dự án (`single-tenant` | `user-scoped` | `multi-tenant` | `service-public`, từ `.agents/project-profile.json` hoặc `tech-design.md`) **trước khi thiết kế**. Không tự bịa `WorkspaceId`/`TenantId` nếu dự án không phải Multi-Tenant.

## Phần A — Áp dụng cho MỌI ứng dụng có Auth (`single-tenant`, `user-scoped`, `multi-tenant`)

1. **Enforce quyền ở cả HTTP lẫn Application boundary**:
   - Route HTTP luôn gắn `[Authorize]` (trừ public/auth endpoint có chủ đích) và CSRF validation khi dùng cookie auth.
   - Command/Query từ HTTP khai báo rõ phạm vi qua interface phù hợp (`IAuthorizedRequest` cho RBAC permission; `IOwnerScopedRequest` khi chỉ chủ sở hữu hoặc Admin được truy cập).
   - Command nội bộ / background worker không có user context phải tách riêng — không dùng chung đường gọi từ HTTP mà bỏ qua kiểm tra quyền.
   - Tuyệt đối không nhận `UserId`, `Role`, `Permission` từ request body làm căn cứ phân quyền; luôn lấy từ authenticated principal (`ICurrentActor`).
2. **Chống IDOR (đặc biệt bắt buộc ở `user-scoped` / B2C)**:
   - Mọi truy vấn detail/update/delete tài nguyên cá nhân phải xác minh `entity.OwnerUserId == currentActor.UserId` (trừ khi actor có permission quản trị tường minh, vd. `orders.manage.all`).
   - Khi gắn FK tới tài nguyên cá nhân khác, xác minh tài nguyên đích thuộc cùng chủ sở hữu.
3. **Quản lý phiên & Thu hồi quyền**:
   - Đổi mật khẩu, khóa tài khoản, hạ quyền hoặc đăng xuất toàn bộ phải cập nhật `SecurityStamp` / revoke session ngay; `OnValidatePrincipal` (hoặc token revocation check) xác minh định kỳ `UserStatus`, `SecurityStamp` và session.
   - Bảo vệ chống mất quyền quản trị cuối cùng (không cho xóa/hạ cấp **Admin/Owner** duy nhất mà không có transaction + lock/concurrency an toàn).

## Phần B — Chỉ áp dụng khi `tenancyMode = multi-tenant`

Dùng đúng `<TenantKey>` theo nghiệp vụ dự án (`TenantId`, `WorkspaceId`, `OrganizationId`, `StoreId` — không ép cứng một tên duy nhất):

1. **Tách Global Entity vs Tenant Entity**:
   - Global (`User`, `UserSession`, `SecurityStamp`): không gắn cứng một tenant duy nhất.
   - Tenant (`Membership`, tài nguyên nghiệp vụ): luôn có `<TenantKey>` và xác minh qua `Membership` đang active.
   - `DefaultTenantId`/`DefaultWorkspaceId` chỉ là gợi ý UI khi đăng nhập — **không** cấp quyền truy cập nếu user không còn membership.
2. **Boundary & Cross-Reference Guard**:
   - Command/Query từ HTTP triển khai `ITenantScopedRequest` (gồm `<TenantKey>` + `RequiredPermission`) để Authorization Behavior đối chiếu `ICurrentActor` với `Membership` trong DB; cấm tin `<TenantKey>` từ body.
   - Mọi cross-reference FK (vd. Order → Product) phải xác minh entity đích thuộc cùng `<TenantKey>`.

## Phần C — Khi `tenancyMode = service-public`

- Bảo vệ bằng API Key / Client Credentials (OAuth2) / mTLS + Rate Limiting + strict request validation; không dựng bảng `User`/`Tenant` không cần thiết.

## Khóa bảng quyền bằng Test

1. Duy trì `RequiredPermissionTests` trong `.UnitTests` ánh xạ từng `IAuthorizedRequest` / `ITenantScopedRequest` → `RequiredPermission` để tránh sót quyền khi thêm use case mới.
2. Test đúng theo `tenancyMode` thực tế:
   - Mọi app có auth: anonymous (`401`), sai role/permission (`403`).
   - `user-scoped`: User A truy cập/sửa/xóa tài nguyên của User B (`403`/`404` đúng contract).
   - `multi-tenant`: không thuộc tenant (`403`), lệch route vs header `<TenantKey>`, cross-tenant ID (`404`/`403`), không rò thông tin user ngoài tenant.
