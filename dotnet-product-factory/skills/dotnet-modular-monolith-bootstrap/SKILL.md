---
name: dotnet-modular-monolith-bootstrap
description: >-
  Use this skill when bootstrapping a brand-new .NET Modular Monolith solution from scratch
  with Central Package Management, 5 BuildingBlocks projects, API/Worker hosts, and Aspire orchestration.
---

# Bootstrap .NET Modular Monolith Solution

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và tham khảo code mẫu trong [building-blocks-blueprint.md](./references/building-blocks-blueprint.md).

## Các bước khởi tạo

1. **Chốt cấu hình nền ở root repo**:
   - Tạo `global.json` chốt đúng .NET SDK version.
   - Tạo `Directory.Build.props` (`TargetFramework`, `Nullable=enable`, `ImplicitUsings=enable`, `Deterministic=true`, `GenerateDocumentationFile=true`).
   - Tạo `Directory.Packages.props` bật `ManagePackageVersionsCentrally=true` và `CentralPackageTransitivePinningEnabled=true` để gom toàn bộ NuGet version về một chỗ.
2. **Tạo 5 project `src/BuildingBlocks/`**:
   - `<Project>.BuildingBlocks.Domain`: `Entity` (Guid v7 + audit), `AggregateRoot` (soft delete, `RowVersion`, `DomainEvents`), `IBusinessRule`, `DomainException`, `Result`/`Result<T>`/`Error`/`ErrorType`.
   - `<Project>.BuildingBlocks.Application`: `ICommand`/`IQuery`, `IClock`, `ICurrentActor`, `IUnitOfWork`, `IOutboxWriter`, `IDomainEventOutboxTranslator`, 4 MediatR pipeline behaviors (`ExceptionHandling`, `Logging`, `Validation`, `Performance`).
   - `<Project>.BuildingBlocks.Contracts`: `IIntegrationEvent`, `PagedResult<T>`.
   - `<Project>.BuildingBlocks.Infrastructure`: `ModuleDbContextBase` (auto audit → clear & dispatch domain events → atomic `SaveChangesAsync` + map concurrency/unique violation), `OutboxMessage`, `InboxMessage`, `DomainEventOutboxDispatcher`, `RabbitMqOptions`/`RabbitMqPublisher`, `SystemClock`.
   - `<Project>.BuildingBlocks.Presentation`: `IEndpoint`, `HttpCurrentActor`, `ResultHttpExtensions.ToProblemDetails()`.
3. **Tạo các Host trong `src/Hosts/` và `src/Aspire/`**:
   - `<Project>.Api`: Composition root — đăng ký Serilog, DataProtection bền, Auth + CSRF middleware, Rate Limiter, MediatR + behaviors, các module, `AddDomainEventOutboxTranslators(...)`, OpenAPI, Health checks, optional dev migration extension.
   - `<Project>.Worker`: Process riêng chạy outbox dispatcher (không kế thừa `appsettings.json` của Api).
   - `<Project>.AppHost` & `<Project>.ServiceDefaults` (Aspire): điều phối SQL Server, RabbitMQ, Api, Worker và OpenTelemetry.
4. **Tạo Solution (`.slnx` hoặc `.sln`)** gom toàn bộ `BuildingBlocks`, `Hosts`, `Aspire` và tạo module đầu tiên bằng [dotnet-module-scaffold](../dotnet-module-scaffold/SKILL.md).

## Kiểm chứng sau bootstrap

1. Chạy `dotnet --version` khớp `global.json`.
2. Chạy `dotnet restore` và `dotnet build` cho `<Project>.BuildingBlocks.Presentation`, `<Project>.Api`, `<Project>.Worker`.
3. Xác nhận `BuildingBlocks` không có bất kỳ `ProjectReference` nào tới `Modules`.
