---
name: fe-api-contract-state
description: >-
  Use this skill when designing or auditing typed Frontend API clients, OpenAPI/DTO type sync,
  runtime schema validation (Zod/Valibot), Cookie+CSRF or Bearer auth flows, RFC 7807 ProblemDetails
  error mapping, realtime clients, and tenancyMode-aligned URLs.
---

# API Client, Type Contract, Auth & Server State

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Mọi giao tiếp HTTP/Realtime phải đi qua lớp `api-client` dùng chung, có kiểm tra kiểu lúc compile lẫn runtime ở biên mạng.

## 1. Typed API Client & Runtime Validation

- Tập trung cấu hình base URL, timeout, `AbortSignal`, headers và parse lỗi trong 1 module `shared/api-client/` duy nhất.
- Đồng bộ chính xác TypeScript types với OpenAPI / Backend DTO (`camelCase`, optional/nullable, enum string/number, ISO-8601 UTC dates). Nếu dự án có `openapi.json`, ưu tiên sinh types (`openapi-typescript`) thay vì chép tay dễ lệch.
- Validate response quan trọng và form payload bằng **Zod** / **Valibot** tại ranh giới API để phát hiện sớm backend đổi schema thay vì crash `Cannot read properties of undefined` sâu trong UI.

## 2. URL & Scope Bám Sát `tenancyMode` Của Backend

- **`single-tenant` / `user-scoped` / `service-public`**: Gọi route chuẩn (`/api/v1/orders`, `/api/v1/profile`); **không** chèn `/workspaces/:id` hay gửi header `X-Workspace-Id` giả.
- **`multi-tenant`**: Truyền `<TenantKey>` đúng vị trí contract quy định (route param `/api/v1/<tenants>/{id}/...` hoặc header đã chốt), và **xóa toàn bộ client query cache/store** ngay khi người dùng chuyển tenant để chống hiện nhầm dữ liệu cũ của tenant trước.

## 3. Auth, CSRF, Refresh Token & Lỗi Chuẩn RFC 7807

- **Cookie Auth (khuyên dùng cho web)**: Bật `credentials: 'include'` (`withCredentials: true`) và tự đọc/gửi CSRF header (`X-XSRF-TOKEN`) cho `POST`/`PUT`/`PATCH`/`DELETE`.
- **Bearer Token (nếu backend yêu cầu)**: Giữ access token trong memory thay vì `localStorage` nếu có refresh cookie `HttpOnly`; chống cơn bão refresh đồng thời bằng single-flight promise (chỉ gọi `/refresh` 1 lần khi nhiều request cùng nhận `401`).
- **Map lỗi RFC 7807 (`ProblemDetails`)**: Parse chuẩn `status`, `title`, `detail`, `errorCode`, `errors` (field validation dictionary) sang model lỗi thống nhất cho UI hiển thị thân thiện theo từng ô nhập liệu — không hiển thị raw JSON hay stacktrace cho người dùng cuối.

## 4. Realtime (SignalR / WebSocket)

- Đóng gói kết nối vào 1 client service quản lý reconnect exponential backoff, hủy đăng ký listener khi unmount và tự đồng bộ lại query cache khi reconnect sau mất mạng.

## Kiểm Chứng

- Viết unit test cho `api-client` (mock HTTP/MSW): `200`/`201`, `400` field validation, `401` refresh/redirect, `403`/`404`/`409`, network timeout và schema mismatch.
- Đối chiếu 100% route + DTO với Backend qua `fe-contract-guardian`.
