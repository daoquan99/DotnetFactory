# Architectural Constitution — .NET Product Factory (Multi-Archetype)

> **Phạm vi áp dụng:** Chỉ áp dụng cho **workspace .NET (`*.sln` / `*.slnx` / `*.csproj`)**. Nếu đang làm việc trong repo thuần ngôn ngữ khác (vd. React/Angular/Next.js độc lập), bỏ qua bộ luật này.

Bộ luật bất biến áp dụng cho toàn bộ thành viên và AI agent trong hệ thống `.NET`. File này chỉ chứa nguyên tắc luôn đúng; quy trình chi tiết cho từng loại dự án nằm trong `skills/`.

## 1. Chọn Kiến Trúc Theo Loại Dự Án (`projectType`)

Ngay Pha 1, chốt rõ `projectType` (có thể lưu tại `.agents/project-profile.json`) và **chỉ áp đúng độ phức tạp tương xứng** — cấm ép kiến trúc 8-project Modular Monolith hay Outbox/RabbitMQ lên thư viện hoặc app desktop đơn giản:

- **`web-api` / `worker-service`** *(Modular Monolith — kiến trúc đầy đủ)*:
  - Mỗi module `<Module>` tổ chức thành **8 project**: `.Domain`, `.Contracts`, `.Application`, `.Infrastructure`, `.Presentation`, `.UnitTests`, `.IntegrationTests`, `.ArchitectureTests`.
  - Chiều phụ thuộc bắt buộc: `.Domain` → chỉ `BuildingBlocks.Domain` (cấm EF Core, ASP.NET, MediatR, SDK ngoài); `.Application` → `.Domain`, `*.Contracts`, `BuildingBlocks.Application` (cấm EF Core/HTTP); `.Infrastructure` → `.Application`, `.Domain`, `.Contracts`, `BuildingBlocks.Infrastructure`; `.Presentation` → `.Application`, `.Contracts`, `BuildingBlocks.Presentation`.
  - Giao tiếp chéo module chỉ qua `*.Contracts` hoặc Integration Events; `BuildingBlocks` không tham chiếu `*.Modules.*`.
- **`class-library`** *(NuGet / SDK / Shared Library)*:
  - Cấu trúc gọn (`src/<Lib>`, `tests/<Lib>.UnitTests`, tùy chọn `benchmarks/`). Giữ bề mặt `public` tối giản (`internal` mặc định), tương thích SemVer, `ConfigureAwait(false)`, zero heavy dependencies, hướng tới Trimming/AOT-safe.
- **`wpf` / `winforms`** *(Windows Desktop)*:
  - Tách triệt để Business Logic & Data Access khỏi UI (`WPF`: MVVM + `CommunityToolkit.Mvvm`; `WinForms`: MVP / MVVM-lite, giữ sạch `Form.Designer.cs`). Mọi tác vụ I/O đều `async`/`await` không block/deadlock UI thread (`Dispatcher`/`Invoke`), quản lý DI qua `Generic Host` và `Dispose()` tài nguyên GDI/event đầy đủ.
- **`aspnet-mvc` / `blazor`** *(Web .NET)*:
  - **MVC**: Controller mỏng + ViewModel riêng (cấm truyền EF Entity thẳng ra View hoặc bind `[HttpPost]` gây over-posting), `[ValidateAntiForgeryToken]`, PRG.
  - **Blazor**: Chốt rõ Render Mode (Static SSR / Interactive Server / WASM / Auto); trên Blazor Server bắt buộc dùng `IDbContextFactory<T>` thay vì giữ `DbContext` sống suốt SignalR Circuit; hủy đăng ký event/`DotNetObjectReference` qua `IAsyncDisposable`.

## 2. Dữ liệu & Transaction *(Áp dụng khi dự án có Persistence/DB)*

- **Một database SQL Server, schema theo module**: Mỗi module có `DbContext` kế thừa `ModuleDbContextBase` và `SchemaName` riêng, lịch sử migration riêng, và đăng ký `I<Module>UnitOfWork : IUnitOfWork` riêng theo module (tránh đè DI `IUnitOfWork` giữa các module trong cùng Host). Không tách DB/schema theo từng khách hàng nếu không có yêu cầu tường minh.
- **Định danh & Audit kế thừa**: Entity dùng `Guid` v7 (`Guid.CreateVersion7()`). Không khai báo lại `CreatedAtUtc`, audit fields, soft-delete hay `RowVersion` của lớp cha (không dùng `new` che CS0108).
- **Atomic Outbox**: Thay đổi nghiệp vụ và `OutboxMessage` commit/rollback trong **cùng một** `SaveChangesAsync`. Không phân tán transaction ngầm giữa các `DbContext`.

## 3. Phạm Vi Cô Lập Dữ Liệu (Isolation Scope) & Bảo Mật

- **Không tự bịa `WorkspaceId`/`TenantId`**: Ngay Pha 1, chốt rõ `tenancyMode` của dự án (có thể lưu tại `.agents/project-profile.json`):
  - **`single-tenant`**: App nội bộ / ERP / 1 tổ chức — cô lập theo RBAC (`Role`/`Permission`) và đơn vị nghiệp vụ nếu có (`BranchId`/`DepartmentId`), **không** thêm `WorkspaceId`/`TenantId`.
  - **`user-scoped`** *(B2C)*: Dữ liệu thuộc từng người dùng — cô lập chặt theo `UserId` từ principal (chống IDOR User A ↔ User B) + Admin RBAC.
  - **`multi-tenant`** *(SaaS)*: Cô lập chặt theo `<TenantKey>` đúng domain (`TenantId`, `WorkspaceId`, `OrganizationId`, `StoreId`) và `Membership` hợp lệ ở mọi read/list/count/update/delete/restore/FK. Tách Global Entity (`User`, `Session`) vs Tenant Entity; `DefaultTenant/Workspace` không đồng nghĩa quyền truy cập.
  - **`service-public`**: API công khai hoặc service-to-service — bảo vệ bằng API Key / Client Credentials / mTLS / Rate Limiting / Input Validation.
- **Khai báo quyền tường minh & không tin client**: Mọi endpoint/use case phải xác định rõ phạm vi (`Public` | `Authenticated` | `PermissionScoped` | `OwnerScoped` | `TenantScoped`). Actor lấy từ authenticated principal (`ICurrentActor`); **không** tin `UserId`, `Role`, `Permission` hay `<TenantKey>` từ request body để phân quyền.
- **Bí mật & Dữ liệu nhạy cảm**: Tuyệt đối không hardcode, in log, trả trong API error detail, đưa vào OpenAPI example hay `VITE_*` bất kỳ secret, token thô, PII nhạy cảm, password hash hay connection string thật nào.

## 4. Hợp đồng lỗi, Thời gian, I/O Ngoài & Observability

- Mọi use case trả `Result` / `Result<T>` (chỉ dùng `DomainException` cho invariant domain bên trong aggregate, được pipeline chuyển thành `Result.Failure`).
- Thời gian nghiệp vụ luôn đọc qua `IClock`; truyền `CancellationToken` xuyên suốt mọi lệnh bất đồng bộ.
- **External I/O & Resilience**: Cấm giữ SQL transaction hoặc `sp_getapplock` trong lúc gọi HTTP/AI/Payment bên ngoài; mọi outbound HTTP đi qua `IHttpClientFactory` kèm timeout/resilience và idempotency key (cho webhook/thanh toán).
- **Cache, Lock & Structured Logging theo đúng Scope**: Cache key và lock key gắn tiền tố theo `tenancyMode` thực tế (`g:` cho single-tenant/global, `u:{userId}:` cho user-scoped, `t:{tenantId}:` cho multi-tenant). Log có cấu trúc kèm `CorrelationId` + `ActorId` *(và `<TenantKey>` chỉ khi multi-tenant)*.
- **Vệ sinh Dependency**: Quản lý toàn bộ NuGet tập trung tại `Directory.Packages.props`; không tự ý thêm package có license thương mại chưa được phê duyệt.

## 5. Trung thực khi kiểm chứng

- Tách rõ mức bằng chứng đã chạy thật: **Compile**, **UnitTests**, **ArchitectureTests**, **SQL/Migration (Testcontainers)**, **HTTP/Hub**, **Broker**, **Manual UI**.
- Không báo “toàn bộ pass” khi mới chạy một phần; thiếu Docker/SQL thì ghi rõ **Not run**, không bỏ qua âm thầm.

## 6. Tự Động Định Tuyến Agent Sau Khi Sửa Code (Post-Code Auto-Routing)

Sau khi hoàn tất bất kỳ thay đổi code nào trong lượt làm việc và trước khi báo kết quả cuối cho người dùng, tự kiểm tra danh sách file đã sửa trong lượt này (`git diff --name-only`) và chủ động gọi đúng các agent kiểm định tương ứng (không chờ nhắc lại):

| Đường dẫn / Loại file vừa sửa | Agent tự gọi |
|---|---|
| `src/Modules/`, `src/Hosts/`, `src/BuildingBlocks/`, `*.cs`, `*.csproj`, `*.xaml` | `security-code-reviewer` + `qa-verifier` |
| `*.Presentation`, `*.Contracts`, `Endpoints/`, `Requests/`, `Hubs/`, `Controllers/`, `ViewModels/`, `Components/`, `*.cshtml`, `*.razor`, `web/` | Thêm `contract-guardian` |
| `Migrations/`, `*DbContext.cs`, `*Configuration.cs`, `*.sql` | Thêm `migration-engineer` (soát snapshot/SQL) |
| `Dockerfile*`, `infra/`, `.github/`, `src/Aspire/` | Thêm `devops-release-engineer` |
| Bug bất đồng bộ / outbox / concurrency chưa rõ nguyên nhân | Gọi `root-cause-investigator` **trước khi sửa** |
| Thay đổi UI `web/` lớn cần kiểm tra luồng runtime / mobile 390px *(On-demand)* | Có thể gọi thêm `e2e-browser-tester` |
| Thay đổi query nặng / bảng lớn / cache / tải cao *(On-demand)* | Có thể gọi thêm `performance-reliability-engineer` |
| Chỉ sửa `.md` / comment / hỏi đáp thuần | Bỏ qua, không gọi agent kiểm định |

## 7. Phân Tầng Model Chính & Phụ Cho `agy` (Unified Model Routing)

Nguồn cấu hình chuẩn duy nhất nằm tại [hooks/model-routing.json](../hooks/model-routing.json) (profile mặc định: **`cross-family`** — phối hợp Gemini 4 + Claude 5.5 để tạo phản biện chéo hệ và dự phòng chéo quota; hỗ trợ override tại `~/.gemini/config/product-factory-models.json` hoặc `<workspace>/.agents/model-routing.json`).

| Vai trò / Agent | `invoke_subagent` (`Model`) | Model chính (`agy` Swarm) | Model phụ / Fallback |
|---|---|---|---|
| **Coordinator** *(Phiên chính)* | — | `Orchestrator (Neon)` | `Orchestrator (Carbon)` → `Gemini 4 Neon (XHigh)` → `Claude Sonnet 5.5 (High)` |
| `solution-architect` (`architect`) | `pro` | `Gemini 4 Carbon (High)` | `Claude Opus 5.5 (High)` → `Gemini 4 Neon (XHigh)` |
| `security-code-reviewer` (`reviewer`) | `pro` | `Claude Opus 5.5 (High)` | `Gemini 4 Carbon (High)` → `Claude Sonnet 5.5 (High)` |
| `root-cause-investigator` (`investigator`) | `pro` | `Gemini 4 Carbon (High)` | `Claude Opus 5.5 (High)` → `Gemini 4 Neon (XHigh)` |
| `backend-engineer` (`backend`) | `inherit` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Neon (High)` |
| `migration-engineer` (`migration`) | `inherit` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)` |
| `frontend-engineer` (`frontend`) | `inherit` | `Claude Sonnet 5.5 (High)` | `Gemini 4 Neon (High)` → `Gemini 4 Neon (Medium)` |
| `product-analyst` (`analyst`) | `inherit` | `Gemini 4 Neon (High)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)` |
| `contract-guardian` (`contract`) | `inherit` | `Claude Sonnet 5.5 (Medium)` | `Gemini 4 Neon (High)` → `Gemini 4 Hydrogen (XHigh)` |
| `qa-verifier` (`verifier`) | `flash` | `Gemini 4 Hydrogen (High)` | `Gemini 4 Neon (Medium)` → `Claude Sonnet 5.5 (Low)` |
| `devops-release-engineer` (`devops`) | `flash` | `Gemini 4 Hydrogen (High)` | `Gemini 4 Neon (Medium)` → `Claude Sonnet 5.5 (Low)` |
| `e2e-browser-tester` (`e2e`, *On-demand*) | `flash` | `Gemini 4 Neon (Medium)` | `Claude Sonnet 5.5 (Medium)` → `Gemini 4 Hydrogen (High)` |
| `performance-reliability-engineer` (`perf`, *On-demand*) | `pro` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)` |
| `dotnet-desktop-engineer` (`desktop`, *On-demand WPF/WinForms*) | `inherit` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Neon (High)` |
| `dotnet-web-ui-engineer` (`dotnet-ui`, *On-demand MVC/Blazor*) | `inherit` | `Claude Sonnet 5.5 (High)` | `Gemini 4 Neon (High)` → `Gemini 4 Neon (Medium)` |

Quy tắc vận hành bắt buộc:
1. **Kiểm tra quota trước khi spawn Swarm:** Coordinator gọi `swarm{action:"models", all:true}` trước khi chạy `swarm{action:"add"}` để xác minh danh sách model khả dụng và `quota_remaining`.
2. **Luật fallback tiết kiệm AI Credits (mặc định `save-credits`):** Hễ quota thường của Model chính về `0` hoặc gặp lỗi capacity → chuyển ngay sang Model phụ kế tiếp (chỉ dùng AI Credits khi cả chính lẫn phụ đều hết). Khi worker đang chạy bị hết quota, dùng `swarm{action:"model", name:..., model:"<model phụ>"}` để **đổi nóng giữ nguyên ngữ cảnh** (không `kill` rồi tạo lại).
3. **Tag ghi đè ngay trong prompt (luôn thắng mặc định):** `[profile:cross-family]` • `[gemini-only]` (Gemini chính, Claude phụ) • `[budget]` (nhẹ/nhanh) • `[use-fallback]` (vào thẳng model phụ) • `[save-credits]` / `[allow-ai-credits]`, hoặc chỉ định model cụ thể bằng ngôn ngữ tự nhiên.
4. **Vai trò phụ & tương thích đa CLI:** Giữ `narrator` và `monitor` không truyền `model` khi `add`. Không thêm trường `model:` vào frontmatter `agents/*.md` để tránh xung đột định dạng giữa Antigravity (`pro`/`inherit`/`flash`) và Claude Code (`opus`/`sonnet`/`haiku`).

## 8. Teamwork Phản Biện Đối Trọng & Chế Độ Giao Việc Đầu-Cuối (Adversarial Debate, Hands-Off & Auto-Wave)

Cả 3 cơ chế dưới đây mặc định **BẬT (`ON`)** để người quản lý chỉ cần giao yêu cầu một lần và nhận thành quả cuối sau khi team tự thảo luận, phản biện và kiểm chứng:

1. **Phản biện 4 Cực Đối Trọng (`adversarialDebate: true`, tối đa `maxDebateRounds = 2` vòng/cửa ải):**
   - **4 góc nhìn bắt buộc:** `product-analyst` (`analyst`) bảo vệ nghiệp vụ/UX; `solution-architect` (`architect`) bảo vệ ranh giới module & độ tối giản; `security-code-reviewer` (`reviewer`) đóng vai Red-Team tấn công cả **Plan (trước khi code)** lẫn **Diff (sau khi code)**; `contract-guardian` (`contract`) + `qa-verifier` (`verifier`) soi khả năng test trước khi code và chất lượng test/contract sau khi code.
   - **Luật chống gật gù (Anti-Sycophancy):** `reviewer` và `verifier` **bị cấm** duyệt kiểu chung chung; phải chỉ ra kịch bản tấn công / edge case / test yếu cụ thể hoặc chứng minh bằng `file:line`/invariant vì sao từng rủi ro đã được đóng.
   - **Tranh luận có trần:** Vòng chuẩn `[proposal]` → `[challenge]` *(chỉ `BLOCKER`/`P0`/`P1` được chặn; `NIT`/`P2` chỉ ghi chú)* → `[revise]` → `[approved]`. Sau `maxDebateRounds` vòng mà chưa thống nhất, Coordinator ra phán quyết `[ruling]` thiên về phương án an toàn hơn và ghi vào Decision Log.
2. **Chế độ Giao Việc Đầu-Cuối (`handsOffMode: true`):**
   - Bỏ dừng hỏi người dùng ở Gate 1 (PRD) và Gate 2 (Tech Design): đội ngũ tự phản biện và chốt Plan/Contract. Với chi tiết phụ chưa nói rõ, team tự chọn mặc định an toàn nhất và ghi minh bạch vào mục **`Giả định đã tự chốt`** trong báo cáo cuối (`Executive Delivery Package`: tóm tắt/cách chạy, biên bản phản biện + giả định, bằng chứng kiểm định 7 mức).
3. **Tự duyệt liên Wave (`autoWaveSignOff: true`) & 4 Điểm Dừng Cứng:**
   - Giữa các Wave, `@architect` + `@reviewer` (`0 P0 / 0 P1`) + `@verifier` (pass `dotnet build`/`test`/`ArchitectureTests`) ký `[approved]` là tự chuyển Wave tiếp theo.
   - **4 điểm dừng cứng (luôn hỏi người dùng):** (1) lỗi P0/P1 hoặc fail test vượt `maxAutoFixRounds` (`3` vòng), (2) thiếu quyết định nghiệp vụ cốt lõi không có mặc định an toàn, (3) thiếu secret/runtime bắt buộc, (4) trước cutover production hoặc hành động phá huỷ (migrate DB production, deploy, push remote).

**Độ ưu tiên bật/tắt (cao → thấp):**

| Mức | Nguồn cấu hình | Cách dùng |
|---|---|---|
| 1 (Cao nhất) | Tag trong prompt | `[manual-gates]` (tắt cả Hands-Off & Auto-Wave) • `[approve-plan]` (chỉ duyệt Plan trước) • `[hands-off]` • `[auto-waves]` • `[debate-off]` / `[debate-on]` |
| 2 | File theo repo | `.agents/factory-mode.json` (`set-auto-wave.ps1 -Scope workspace ...`) |
| 3 (Mặc định) | File global toàn máy | `~/.gemini/config/product-factory-mode.json` (`set-auto-wave.ps1 -State on\|off -HandsOff on\|off -Debate on\|off`) |
