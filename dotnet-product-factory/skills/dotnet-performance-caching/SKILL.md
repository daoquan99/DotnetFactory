---
name: dotnet-performance-caching
description: >-
  Use this skill when optimizing EF Core/Dapper queries, designing SQL Server composite indexes,
  implementing HybridCache or Redis with isolation-safe cache keys, preventing N+1 or cache
  stampedes, and planning load tests in .NET Modular Monolith systems.
---

# Hiệu Năng Truy Vấn, Indexing & Caching An Toàn Theo Scope

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Chỉ tối ưu dựa trên dữ liệu/nút thắt thực tế — không thêm cache hoặc complexity khi truy vấn đơn giản đã đủ nhanh.

## 1. EF Core & Dapper Query Hygiene

- **Read path chỉ đọc**: Luôn gắn `.AsNoTracking()` (hoặc projection `.Select(...)` thẳng sang DTO) cho Query handler; lưu ý entity lồng bên trong DTO/record vẫn bị EF Core track mặc định nếu thiếu `.AsNoTracking()`.
- **Tránh bẫy premature materialization & SARGability (chuẩn `dotnet/skills` MIT)**:
  - Kiểm tra ranh giới `IQueryable<T>` vs `IEnumerable<T>` trong helper (đừng kéo toàn bộ bảng lên RAM rồi mới `.Where()` hay enumerate lại 2 lần); dùng `.TagWith("...")` + command logging để đếm chính xác số câu SQL.
  - Viết điều kiện tìm kiếm thân thiện index (SARGable): dùng nửa khoảng `CreatedAt >= start && CreatedAt < end` thay vì bọc hàm `CreatedAt.Year == year`.
  - Chỉ đánh lỗi dựa trên bằng chứng code/SQL/migration thật (không báo nhầm vòng lặp sửa entity rồi gọi 1 lần `SaveChangesAsync()` là `SaveChanges` trong vòng lặp).
- **Chống N+1 & Cartesian Explosion**:
  - Cấm gọi query DB bên trong vòng lặp `foreach`.
  - Khi cần `Include` từ 2 collection trở lên, dùng `.AsSplitQuery()` hoặc tách truy vấn projection/Dapper.
- **Phân trang & Giới hạn tập kết quả**:
  - Mọi endpoint list bắt buộc có giới hạn `MaxPageSize` (vd. 100); không cho tải không giới hạn toàn bảng (`ToListAsync()` không `Take`).
  - Với bảng lớn / feed / lịch sử nhiều triệu dòng, ưu tiên **Keyset (Cursor) Pagination** theo `(CreatedAtUtc, Id)` thay vì `OFFSET` sâu.

## 2. Thiết kế Index SQL Server khớp `tenancyMode`

- **Single-Tenant**: Đặt cột lọc chọn lọc nhất + cột sort ở đầu index (vd. `(Status, CreatedAtUtc DESC, Id)` kèm `INCLUDE (...)` cho cột hiển thị).
- **User-Scoped (B2C)**: Đưa `OwnerUserId` lên đầu composite index cho các truy vấn tài nguyên cá nhân (vd. `(OwnerUserId, CreatedAtUtc DESC)`).
- **Multi-Tenant**: Luôn đưa `<TenantKey>` làm cột dẫn đầu của composite/unique index (vd. `(<TenantKey>, Code)`, `(<TenantKey>, Status, CreatedAtUtc DESC)`).
- Với bảng có soft-delete (`IsDeleted`), cân nhắc **Filtered Index** (`WHERE IsDeleted = 0`) để giảm kích thước index và tránh trùng unique với bản ghi đã xóa mềm (nếu nghiệp vụ cho tái sử dụng mã).

## 3. Caching An Toàn (`HybridCache` / Redis)

- **Bắt buộc prefix khóa cache theo đúng `tenancyMode`** (tuyệt đối không để user/tenant A đọc nhầm cache của user/tenant B):
  - `single-tenant` / global: `g:{module}:{entity}:{key}`
  - `user-scoped`: `u:{userId}:{module}:{entity}:{key}`
  - `multi-tenant`: `t:{tenantId}:{module}:{entity}:{key}`
- **Chống Cache Stampede & Stale Data**:
  - Ưu tiên `HybridCache` (.NET 9+/10+) để có sẵn chống stampede (single-flight) + 2 tầng L1/L2.
  - Luôn đặt TTL rõ ràng (thêm jitter nhẹ với cache nóng) và chốt chiến lược invalidation (theo tag / event sau commit DB, không invalidate trước khi transaction thành công).
  - Không cache dữ liệu chứa thông tin phân quyền thay đổi nhạy cảm với TTL dài nếu chưa có cơ chế thu hồi tức thì.

## Kiểm chứng

- Rà lại SQL sinh ra từ EF Core / Dapper (`ToQueryString()` hoặc integration test SQL), kiểm tra sự có mặt của index trong migration script.
- Viết test cô lập cache theo `tenancyMode` (chứng minh key khác user/tenant không đụng nhau) và test giới hạn `MaxPageSize`.
