---
name: dotnet-cqrs-vertical-slice
description: >-
  Use this skill when implementing or repairing a backend vertical slice (command, query, validator,
  handler, domain behavior, repository port, DI) inside a single Modular Monolith module.
---

# CQRS & Vertical Slice trong Module

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và xem code mẫu tại [vertical-slice-example.md](./examples/vertical-slice-example.md). Không tự ý mở rộng phạm vi sang auth hệ thống hay sửa module khác ngoài `*.Contracts`.

## Quy trình triển khai 1 slice

1. **Trace từ đầu tới cuối trước khi gõ code**:
   `Endpoint -> Request -> Command/Query -> Validator -> Handler -> Aggregate/Repository -> UnitOfWork.SaveChangesAsync -> Result/DTO/DomainEvent`.
   Đọc 1 slice lân cận đang chạy tốt trong cùng module để theo đúng naming và cấu trúc thư mục (`<Aggregates>/Commands/<Verb><Noun>/`, `Queries/<Gets|Searches>.../`).
2. **Domain trước, Transport sau**:
   - Aggregate bảo vệ invariant (state machine, transition rules), phát `DomainEvent` qua `RaiseDomainEvent(...)`.
   - Không tạo generic `Update` cho phép đổi cùng lúc identity, owner/tenant key (nếu có), status và thông tin nhạy cảm; tách hành vi theo domain verb.
   - Không khai báo lại `Id`, `CreatedAtUtc`, `IsDeleted`, `RowVersion` từ `Entity`/`AggregateRoot` (cấm thêm `new`).
3. **Application layer (CQRS & Validation)**:
   - Dùng đúng `ICommand`, `ICommand<T>`, `IQuery<T>` từ `<Project>.BuildingBlocks.Application.Abstractions.CQRS` và `I<Module>UnitOfWork` riêng của module (không inject `IUnitOfWork` chung để tránh đè DI giữa các module).
   - `Validator` (FluentValidation) chỉ kiểm tra shape/độ dài/giá trị đầu vào; quy tắc trạng thái giữ ở Domain.
   - Handler dùng `IClock` cho thời gian, truyền `CancellationToken` đầy đủ, kiểm tra `Result.IsFailure` trước khi save hoặc gọi side effect, và kiểm tra quyền/cô lập đúng theo `tenancyMode` của dự án (`IAuthorizedRequest` / `IOwnerScopedRequest` / `ITenantScopedRequest`).
   - Application tuyệt đối không trả `IResult` hay đọc `HttpContext`/cookie.
4. **Cross-module & DI**:
   - Cần dữ liệu module khác: gọi qua `*.Contracts` hoặc khai báo port trong `.Application/Abstractions` và đặt adapter ở Host.
   - Đăng ký repository, port, outbox translator (nếu có) vào `DependencyInjection.cs` của module; kiểm tra MediatR & FluentValidation assembly scan.

## Kiểm chứng

1. Build `.Application`, `.Infrastructure`, `.Presentation` của module đang sửa.
2. Viết unit test trong `.UnitTests` cho happy path, domain invariant failure, sai quyền/phạm vi cô lập theo `tenancyMode` và edge cases (không viết test chỉ assert class tồn tại).
3. Chạy `dotnet test src/Modules/<Module>/<Project>.Modules.<Module>.UnitTests` và `ArchitectureTests`.
