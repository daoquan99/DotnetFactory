---
name: dotnet-observability-resilience
description: >-
  Use this skill when configuring OpenTelemetry, Serilog structured logging, health checks,
  HTTP client resilience (timeouts, retries, circuit breakers), outbound idempotency, or graceful
  shutdown in .NET Modular Monolith hosts and Aspire ServiceDefaults.
---

# Observability, Structured Logging & HTTP Resilience

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Đảm bảo mọi lỗi production đều truy vết được trong vài phút mà không làm lộ dữ liệu nhạy cảm, và mọi lời gọi mạng ngoài đều có giới hạn bảo vệ.

## 1. OpenTelemetry & Structured Logging

- **Aspire `ServiceDefaults` / OpenTelemetry**: Bật tracing + metrics chuẩn cho ASP.NET Core, `HttpClient`, EF Core/SQL Client và RabbitMQ/messaging (propagating `traceparent` qua HTTP header và `OutboxMessage` headers).
- **Log có cấu trúc (Serilog / `ILogger`)**:
  - Luôn dùng message template (`"Order {OrderId} created"`), cấm nội suy chuỗi `$"..."` trong log.
  - Tự động enrich `CorrelationId` / `TraceId` và `ActorId` *(chỉ enrich `<TenantKey>` khi `tenancyMode = multi-tenant`)*.
  - **Cấm tuyệt đối** log mật khẩu, token, cookie, `Authorization` header, API key, connection string thật hoặc PII nhạy cảm (CCCD, số thẻ, nội dung email cá nhân).

## 2. Health Checks & Graceful Shutdown

- Tách rõ 2 đầu kiểm tra cho container/orchestrator:
  - `/health/live` (Liveness): chỉ kiểm tra process còn sống (không chạm DB/Broker để tránh restart hàng loạt khi DB chập chờn).
  - `/health/ready` (Readiness): kiểm tra các phụ thuộc thiết yếu (SQL Server, RabbitMQ, Redis nếu có) với timeout ngắn (vd. 2–3s).
- Truyền `CancellationToken` (`stoppingToken` / `HttpContext.RequestAborted`) xuống tới DB/HTTP để `Api` và `Worker` dừng êm khi nhận `SIGTERM`, hoàn tất dở dang trước khi thoát.

## 3. External I/O & Resilience (`Microsoft.Extensions.Http.Resilience`)

- **Không bao giờ giữ SQL transaction hoặc `sp_getapplock` khi gọi HTTP/AI/Payment/Email bên ngoài**: tách thành `Claim state (DB)` → `Call external I/O` → `Save result (DB)`.
- Mọi outbound HTTP client đăng ký qua `AddHttpClient<T>()` + `AddStandardResilienceHandler()` (hoặc policy tùy chỉnh rõ ràng: attempt timeout, total timeout, exponential backoff + jitter, circuit breaker).
- **An toàn Retry & Idempotency**:
  - Chỉ tự động retry cho lỗi tạm thời (`408`, `429`, `5xx`, network error) trên request **an toàn/idempotent** (`GET`, hoặc `POST`/`PUT` có `Idempotency-Key` được phía đối tác hỗ trợ).
  - Webhook / payment callback đầu vào phải xác minh chữ ký (HMAC/signature) và chống xử lý trùng bằng unique key trong DB (`InboxMessage` hoặc bảng event idempotency).

## Kiểm chứng

- Build cả `Api`, `Worker`, `ServiceDefaults`; kiểm tra config options binding và verify không có secret/PII bị in ra trong unit/integration test log.
- Với HTTP client quan trọng, viết unit test mô phỏng timeout / `503` / `429` để xác nhận resilience handler hoạt động đúng và không nuốt lỗi âm thầm.
