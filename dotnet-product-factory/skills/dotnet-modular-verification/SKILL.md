---
name: dotnet-modular-verification
description: >-
  Use this skill when selecting scoped build/test commands for Modular Monolith changes,
  auditing verification evidence, or preparing a structured QA verification report.
---

# Kiểm Chứng Đúng Phạm Vi & Báo Cáo Trung Thực

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Chạy đúng kiểm chứng cần thiết theo phạm vi thay đổi — không lãng phí build cả solution cho 1 thay đổi nhỏ, nhưng không bỏ sót tầng bị ảnh hưởng.

## Ma trận chọn lệnh kiểm chứng

| Phạm vi thay đổi | Lệnh tối thiểu cần chạy |
|---|---|
| 1 module (`.Domain`/`.Application`/`.Presentation`) | `dotnet build src/Modules/<M>/<P>.Modules.<M>.Presentation/<P>.Modules.<M>.Presentation.csproj --no-restore` + `dotnet test ...UnitTests` + `dotnet test ...ArchitectureTests` |
| Đổi `*.Contracts` của module | Build & UnitTests của module đó **cộng thêm** tất cả module tiêu thụ `*.Contracts` đó + Host `Api`/`Worker` |
| Đổi EF mapping / Migration | Kiểm tra `dotnet ef migrations has-pending-model-changes`, review SQL script + chạy `...IntegrationTests` (cần Docker) |
| Đổi `BuildingBlocks` hoặc Host DI / Auth | Build cả `<Project>.Api` và `<Project>.Worker` + Unit/ArchitectureTests các module bị ảnh hưởng |
| Đổi Frontend (`web/`) | `npm run build` trong `web/` (hoặc build từng app bị ảnh hưởng) + kiểm tra khớp DTO/route với Backend |
| Chỉ sửa tài liệu / Skill / Agent | Kiểm tra YAML frontmatter, link tương đối, `git diff`; **không** chạy API hay migration chỉ để test tài liệu |

## Quy tắc kiểm chứng bắt buộc

- **IntegrationTests**: Kiểm tra `docker info` trước khi chạy Testcontainers (`MsSql`, `RabbitMq`). Thiếu Docker thì ghi **Not run (no Docker)**, không thay bằng InMemory/SQLite.
- **Không tự sửa code khi đóng vai QA/Reviewer**: Nếu đang chạy trong vai `qa-verifier` hoặc `security-code-reviewer`, chỉ chạy lệnh, chụp nguyên văn lỗi và trả về cho Builder sửa.
- **Phân biệt lỗi mới vs lỗi nền**: Đối chiếu `git status` / `git diff` để báo rõ lỗi nào do thay đổi mới gây ra, lỗi nào đã tồn tại từ trước.

## Mẫu kỹ thuật viết Test hiệu quả (tránh chậm & tránh mock rỗng)

- **Chia sẻ Testcontainers theo Collection (`ICollectionFixture<T>`)**: Khởi tạo 1 container `MsSql` / `RabbitMq` dùng chung cho nhóm integration tests; dọn dữ liệu giữa các test bằng `Respawn` hoặc transaction/schema sạch thay vì tạo mới container mỗi class.
- **HTTP Integration (`WebApplicationFactory`)**: Override auth bằng Test Auth Handler có thể đổi `UserId`/`Roles`/`<TenantKey>` theo từng test case; thay `IClock` bằng `FakeClock` / `FakeTimeProvider` để test hết hạn/lịch chạy ổn định.
- **Chống test giả (anti-over-mocking)**: Không viết test chỉ verify mock tự trả về giá trị cứng mà bỏ qua domain invariant, validation, nhánh `Result.Failure` hoặc `UniqueConstraintViolationException`.

## Mẫu báo cáo kiểm chứng chuẩn

Mỗi báo cáo kết thúc phải tách rõ 7 mức (mức nào chưa chạy ghi `Not run`):
1. **Compile**: project nào build pass/fail.
2. **UnitTests**: số pass / fail / skip.
3. **ArchitectureTests**: xác nhận ranh giới layer & cross-module isolation.
4. **SQL / Migration**: model check, SQL review, Testcontainers SQL pass/Not run.
5. **HTTP / Contracts**: route đăng ký, auth 401/403 (và IDOR / cross-tenant theo `tenancyMode`), DTO khớp FE.
6. **Outbox / Broker**: RabbitMQ / Inbox dedupe pass/Not run.
7. **Runtime UI / E2E**: kết quả Playwright / `e2e-browser-tester` hoặc thao tác tay (nếu có) và giới hạn còn lại.
