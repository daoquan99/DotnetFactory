---
name: dotnet-module-scaffold
description: >-
  Use this skill when adding a new bounded-context business module with the standard 8-project
  layout, schema-isolated DbContext, NetArchTest rules, DI registration, and Host wiring.
---

# Scaffold Module Nghiệp Vụ (8 Projects)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Sử dụng script đi kèm [new-module.ps1](./scripts/new-module.ps1) để sinh khung chuẩn 100%, tránh lệch `ProjectReference` hoặc thiếu test kiến trúc.

## Ma trận ProjectReference chuẩn

| Project | Tham chiếu được phép |
|---|---|
| `.Domain` | `BuildingBlocks.Domain` |
| `.Contracts` | `BuildingBlocks.Contracts` |
| `.Application` | `.Domain`, `.Contracts` của module, `*.Contracts` module khác, `BuildingBlocks.Application` |
| `.Infrastructure` | `.Application`, `.Domain`, `.Contracts`, `BuildingBlocks.Infrastructure` |
| `.Presentation` | `.Application`, `.Contracts`, `BuildingBlocks.Presentation` |
| `.UnitTests` | `.Domain`, `.Application` |
| `.IntegrationTests` | `.Infrastructure`, `.Presentation`, `.Application`, `.Contracts` |
| `.ArchitectureTests` | `.Domain`, `.Application`, `.Contracts`, `.Infrastructure`, `.Presentation` |

## Quy trình tạo module mới

1. **Chạy thử (Dry-Run)** kiểm tra danh sách file sẽ tạo:
   ```powershell
   ./dotnet-product-factory/skills/dotnet-module-scaffold/scripts/new-module.ps1 -ProjectName <Project> -ModuleName <Module> -DryRun
   ```
2. **Sinh toàn bộ 8 project**:
   ```powershell
   ./dotnet-product-factory/skills/dotnet-module-scaffold/scripts/new-module.ps1 -ProjectName <Project> -ModuleName <Module>
   ```
3. **Đưa vào Solution**: Thêm 8 `.csproj` vừa tạo vào `.slnx` / `.sln` (hoặc `dotnet sln add`).
4. **Nối vào Composition Root**:
   - Trong `<Project>.Api`: tham chiếu `.Application`, `.Contracts`, `.Infrastructure`, `.Presentation` của module; gọi `Add<Module>Application()`, `Add<Module>Infrastructure(configuration)`, `Add<Module>Presentation()`, và `AddDomainEventOutboxTranslators(typeof(<Module>DbContext).Assembly)` nếu có outbox translator.
   - Trong `<Project>.Worker`: tham chiếu `.Application`, `.Contracts`, `.Infrastructure` của module; đăng ký `Add<Module>Application()`, `Add<Module>Infrastructure(configuration)` và `AddDomainEventOutboxTranslators(...)` để worker xuất outbox sang broker.
5. **Tạo Migration khởi tạo** theo [dotnet-efcore-module-persistence](../dotnet-efcore-module-persistence/SKILL.md).

## Kiểm chứng

1. `dotnet build src/Modules/<Module>/<Project>.Modules.<Module>.Presentation/<Project>.Modules.<Module>.Presentation.csproj`
2. `dotnet test src/Modules/<Module>/<Project>.Modules.<Module>.ArchitectureTests`
3. Build `<Project>.Api` và `<Project>.Worker` để chắc chắn DI và references hợp lệ.
