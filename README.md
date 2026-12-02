# Product Factory Kit — .NET & Frontend AI Agent Plugins

Bộ plugin tái sử dụng (**Skills + Rules + Hooks + Full-SDLC AI Agents**) tương thích **Google Antigravity (`agy`)**, **Claude Code** và **Codex CLI**, hỗ trợ vận hành độc lập hoặc song song cho cả hệ sinh thái **.NET đa archetype** và **Frontend hiện đại**.

## 2 Plugin trong Repository

| Plugin | Phiên bản | Phạm vi hỗ trợ | Thành phần | Tài liệu chi tiết |
| :--- | :---: | :--- | :--- | :--- |
| **`dotnet-product-factory`** | `v1.2.0` | **7 archetype `.NET`**: Web API (Modular Monolith), Class Library / NuGet, WPF, WinForms, ASP.NET Core MVC, Blazor, Worker Service | `17 skills` • `14 agents` (10 core + 4 on-demand) • `1 rule` • `1 hook` | [dotnet-product-factory/README.md](./dotnet-product-factory/README.md) |
| **`frontend-product-factory`** | `v1.0.0` | **3 framework FE**: React + Vite, Next.js (App Router), Modern Angular (Standalone + Signals) | `8 skills` • `9 agents` (7 core + 2 on-demand) • `1 rule` • `1 hook` | [frontend-product-factory/README.md](./frontend-product-factory/README.md) |

## Điểm Nổi Bật

- **Linh hoạt 4 chế độ cô lập dữ liệu (`tenancyMode`)**: `single-tenant` | `user-scoped` | `multi-tenant` (khóa domain tùy chọn như `TenantId`/`WorkspaceId`/`OrganizationId`) | `service-public` — không tự bịa `WorkspaceId`/`TenantId` cho dự án không cần Multi-Tenant.
- **Đúng độ phức tạp theo loại dự án (`projectType` / `framework`)**: Tự nhận diện từ `.agents/project-profile.json`, `.agents/fe-profile.json`, file cấu hình (`angular.json`, `next.config.*`, `vite.config.*`) hoặc prompt — không ép kiến trúc 8-project Web API lên Class Library hay WinForms/WPF.
- **Phân tầng Model Chính & Phụ thống nhất cho `agy`**: Tập trung tại [dotnet-product-factory/hooks/model-routing.json](./dotnet-product-factory/hooks/model-routing.json) và [frontend-product-factory/hooks/model-routing.json](./frontend-product-factory/hooks/model-routing.json) với 3 profile (`cross-family` mặc định Gemini 4 + Claude 5.5, `gemini-only`, `budget`) và luật `save-credits` tự chuyển model phụ khi hết quota thường.
- **Phản biện đối trọng (Adversarial Debate) & Post-Code Auto-Routing**: Tự động định tuyến nhóm agent kiểm định read-only (Security, Contract, QA/E2E) sau khi sửa code, không xung đột khi bật cả 2 plugin cùng lúc.

## Cài Đặt Nhanh (Antigravity `agy`)

```powershell
# Sao chép 2 plugin vào thư mục plugin toàn máy của Antigravity
Copy-Item -Path .\dotnet-product-factory   -Destination "$env:USERPROFILE\.gemini\config\plugins\dotnet-product-factory"   -Recurse -Force
Copy-Item -Path .\frontend-product-factory -Destination "$env:USERPROFILE\.gemini\config\plugins\frontend-product-factory" -Recurse -Force

# Kiểm tra & bật plugin
agy plugin list
agy plugin enable dotnet-product-factory
agy plugin enable frontend-product-factory
```

## Kiểm Chứng Tự Động (218 Tests)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-hooks.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-frontend-factory.ps1
```

## Ghi Đè Nhanh Bằng Tag Trong Prompt

- **Loại dự án / Framework**: `[web-api]` • `[class-library]` • `[wpf]` • `[winforms]` • `[mvc]` • `[blazor]` • `[react-vite]` • `[nextjs]` • `[angular]`
- **Cô lập dữ liệu**: `[single-tenant]` • `[user-scoped]` • `[multi-tenant:OrganizationId]` • `[service-public]`
- **Model & Quota**: `[cross-family]` • `[gemini-only]` • `[budget]` • `[use-fallback]` • `[save-credits]` • `[allow-ai-credits]`
- **Chế độ duyệt**: `[hands-off]` • `[approve-plan]` • `[manual-gates]` • `[debate-off]`
