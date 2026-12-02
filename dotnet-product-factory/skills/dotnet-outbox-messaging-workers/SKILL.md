---
name: dotnet-outbox-messaging-workers
description: >-
  Use this skill when implementing transactional outbox/inbox, RabbitMQ event publishing,
  idempotent consumers, BackgroundService workers, distributed locks, or Aspire messaging config.
---

# Transactional Outbox/Inbox, Workers & Aspire

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Đảm bảo giao nhận event bền vững, idempotent và tách bạch cấu hình theo từng process.

## Chuỗi Outbox → Broker → Inbox

1. **Ghi Outbox Atomic**:
   - Aggregate phát `DomainEvent` → `ModuleDbContextBase.SaveChangesAsync` gọi `IDomainEventOutboxTranslator` tạo `OutboxMessage` → commit chung một transaction SQL.
   - Mọi `IDomainEventOutboxTranslator` mới **phải đăng ký ở cả `<Project>.Api` và `<Project>.Worker`**.
2. **Worker & Broker (`RabbitMQ`)**:
   - Dispatcher chỉ đánh dấu `PublishedAtUtc` khi broker xác nhận nhận tin thật (publisher confirms). Không đánh dấu đã gửi khi ở chế độ simulator/no-op.
   - Parse AMQP/AMQPS URI bằng client API chuẩn (giữ nguyên TLS, port, vhost, ký tự escape); tuyệt đối không log raw URI/password.
3. **Consumer Idempotency (`InboxMessage`)**:
   - Tạo unique index `(ConsumerName, MessageId)` trên bảng `InboxMessages`.
   - Xử lý business logic + ghi `InboxMessage` hoàn tất trong cùng transaction; bắt unique conflict khi replay.
   - Tạo **DI scope mới cho mỗi message** (đặc biệt khi chạy `Task.WhenAll` song song) để tránh rò `DbContext` hoặc `ICurrentActor` giữa các luồng/người dùng/tenant.

## Concurrency & Stale-Work Watchdog cho Worker nền

- Khi cần tuần tự hoá công việc theo session/aggregate trên nhiều API instance, dùng SQL application lock (`sp_getapplock` trên connection riêng theo key `{scope}:{resource}:{id}` — `scope` là `tenantId` nếu Multi-Tenant, `userId` nếu User-Scoped, hoặc tên module nếu Single-Tenant) kết hợp `RowVersion`.
- Cấm giữ SQL transaction hoặc `sp_getapplock` trong lúc gọi HTTP/AI/Payment bên ngoài; tách bước claim trạng thái (`Pending` → `Processing`) → gọi external I/O → commit kết quả.
- Với tác vụ bất đồng bộ có nguy cơ kẹt khi crash, thiết kế watchdog `BackgroundService` định kỳ thu hồi bản ghi quá ngưỡng qua command sở hữu (optimistic concurrency) thay vì sửa thẳng DB.

## Cấu hình Process & Aspire

- `Api` và `Worker` là **2 process độc lập** (`appsettings.json` riêng). Kiểm tra bind `Messaging:RabbitMq` vs `ConnectionStrings:rabbitmq` của Aspire cho cả hai.
- `.WithReference()` và `.WaitFor()` trong Aspire `AppHost` chỉ truyền config và chờ port mở — không thay thế việc kiểm tra migration readiness hay quyền user RabbitMQ.

## Kiểm chứng

- Verify config binding & build cả `Api` và `Worker`.
- Dùng Testcontainers `RabbitMq` + `MsSql` để test retry, duplicate message (inbox dedupe) và crash path; tách rõ mức chứng minh broker thật vs unit mock.
