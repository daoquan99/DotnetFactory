---
name: dotnet-legacy-migration
description: >-
  Use this skill when incrementally migrating an existing legacy codebase (.NET Framework,
  ASP.NET MVC/WebForms, N-tier monolith, Node, PHP, Java, Python) to .NET Modular Monolith using
  Strangler Fig, Contract-First parity, Golden Characterization Tests, and safe data cutover.
---

# Migration Từng Phần Sang .NET Modular Monolith (Strangler Fig)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và chốt rõ `tenancyMode` thực tế của hệ thống cũ trước khi thiết kế (không tự thêm `WorkspaceId`/`TenantId` nếu hệ thống cũ không có). Tuyệt đối không viết lại "Big Bang" một lần không có đối chiếu hành vi.

## Quy trình 5 bước an toàn

1. **Khảo sát & Khoanh lát cắt (Slice Inventory)**:
   - Liệt kê endpoint/job/bảng DB của hệ thống cũ theo nhóm nghiệp vụ ít phụ thuộc nhất trước (leaf module → core module → auth/billing sau cùng).
   - Chốt hợp đồng tương thích (`docs/specs/<slice>/parity-contract.md`): HTTP method, route, payload JSON (camelCase/PascalCase, format ngày giờ, enum), mã lỗi HTTP và side effects (email/webhook/event/DB row).
2. **Khóa hành vi bằng Golden Characterization Tests**:
   - Trước khi port code, ghi lại các cặp Input → Output thật của hệ thống cũ (happy path, lỗi validation, quyền hạn, biên làm tròn tiền tệ/ngày giờ, giá trị `null`/rỗng).
   - Chạy cùng bộ test fixture này trên module `.NET` mới để chứng minh **behavioral parity 100%** (mọi khác biệt có chủ đích phải ghi rõ trong `parity-contract.md`).
3. **Chiến lược Dữ liệu & Tách Schema an toàn**:
   - **Expand → Migrate → Contract**: thêm bảng/cột ở schema module mới trước, không xóa/đổi tên cột cũ khi hệ thống cũ còn đọc ghi.
   - Khi cần chạy song song hai hệ thống: chọn rõ một **Source of Truth** cho từng bảng; nếu dùng dual-write hoặc CDC/backfill, phải có **idempotency key** và script đối soát tổng bản ghi / checksum (`reconciliation`).
4. **Strangler Fig Routing & Shadow / Canary**:
   - Đặt reverse proxy (YARP / Nginx / API Gateway) định tuyến dần từng route sang `.NET` mới; ưu tiên chạy **Shadow Read / Diff** cho endpoint chỉ đọc trước khi chuyển write traffic.
   - Chuẩn bị sẵn **công tắc rollback tức thì** (chuyển route ngược về legacy) và quy trình xử lý dữ liệu phát sinh trong cửa sổ cutover.
5. **Tháo bỏ Legacy (Decommission)**:
   - Chỉ tắt route/bảng cũ sau khi hệ thống mới chạy ổn định qua thời gian theo dõi (logs, error rate, latency, đối soát dữ liệu sạch) và được người dùng phê duyệt tại điểm dừng cutover.

## Kiểm chứng bắt buộc

- Golden Characterization Tests pass 100% giữa hành vi cũ và mới.
- Build + `UnitTests` + `ArchitectureTests` + `IntegrationTests` (Testcontainers SQL thật cho migration/backfill).
- Báo cáo rõ: route nào đã port, khác biệt có chủ đích (nếu có), chiến lược rollback và những phần chưa cutover.
