---
name: dotnet-efcore-module-persistence
description: >-
  Use this skill when modifying EF Core SQL Server mappings, generating module migrations,
  tuning indexes/constraints, writing Dapper read queries, or planning safe data backfills.
---

# EF Core SQL Server & Migration theo Module

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và `DbContext` + snapshot thực tế của module trước khi sửa.

## Thiết kế mapping & truy vấn

1. **Schema riêng, 1 DB chung**: Mỗi module giữ `SchemaName` và bảng `__EFMigrationsHistory` riêng trong schema đó. Không tạo schema theo từng khách hàng.
2. **Bảo vệ race condition & concurrency**:
   - Unique email/code/membership phải có **Unique Index** ở DB (không chỉ check `AnyAsync` trước save).
   - Bật `IsRowVersion()` cho `AggregateRoot.RowVersion` để chống ghi đè đồng thời.
3. **Chống rò dữ liệu theo đúng `tenancyMode` trong mọi truy vấn**:
   - **Nếu `multi-tenant`**: bảo vệ list, detail, count, restore, Dapper raw SQL và FK lookup theo `<TenantKey>` thực tế (vd. `@TenantId` / `@WorkspaceId` / `@OrganizationId`); khi dùng `.IgnoreQueryFilters()` (tìm bản ghi soft-delete) vẫn phải giữ điều kiện lọc `<TenantKey>`.
   - **Nếu `user-scoped`**: lọc theo `OwnerUserId` (`@UserId`) cho tài nguyên cá nhân (trừ query quản trị có quyền tường minh).
   - **Nếu `single-tenant`**: không thêm cột `<TenantKey>` giả; bảo vệ soft-delete filter, index theo khóa truy vấn thực tế và kiểm tra quyền ở boundary Application.
   - Dapper / Stored Procedure dùng tên tham số PascalCase (`@Id`, `@UserId`, `@TenantId`...) và luôn parameterize.
4. **Atomic Entity + Outbox**:
   - Giữ commit qua `ModuleDbContextBase`; không thêm distributed transaction giữa các `DbContext` khác module.

## Sinh & kiểm tra Migration

1. Chạy từ root (kiểm tra `dotnet ef --version` trước):
   ```powershell
   dotnet ef migrations add <MigrationName> `
     --project src/Modules/<Module>/<Project>.Modules.<Module>.Infrastructure `
     --startup-project src/Hosts/<Project>.Api `
     --context <Module>DbContext
   ```
2. Kiểm tra chênh lệch model chưa tạo migration:
   ```powershell
   dotnet ef migrations has-pending-model-changes `
     --project src/Modules/<Module>/<Project>.Modules.<Module>.Infrastructure `
     --startup-project src/Hosts/<Project>.Api `
     --context <Module>DbContext
   ```
3. Xuất SQL review (`dotnet ef migrations script <Prev> <New> ...`) để kiểm tra `uniqueidentifier`, `rowversion`, độ dài `nvarchar`, FK, index và bước backfill nếu thêm cột `NOT NULL` vào bảng có dữ liệu sẵn.
4. **Cấm** tự ý sửa migration cũ đã apply trên môi trường khác hoặc chạy `dotnet ef database update` / `EnsureCreated()` nếu chưa được chỉ rõ database đích.

## Kiểm chứng

- Chạy `IntegrationTests` dùng Testcontainers `MsSql` trên môi trường cô lập (không thay SQL Server bằng EF InMemory/SQLite). Nếu thiếu Docker, báo rõ **Not run**.
