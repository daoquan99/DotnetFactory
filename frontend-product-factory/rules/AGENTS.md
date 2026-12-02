# Architectural Constitution — Frontend Product Factory (React / Next.js / Angular)

> **Phạm vi áp dụng:** Chỉ áp dụng cho **workspace hoặc thư mục Frontend** (`package.json`, `vite.config.*`, `next.config.*`, `angular.json`, `web/`). Nếu đang làm việc trong repo thuần Backend không có UI JS/TS, bỏ qua bộ luật này.

Bộ luật bất biến áp dụng cho toàn bộ thành viên và AI agent Frontend. Quy trình chi tiết theo từng framework nằm trong `skills/`.

## 1. Framework & Ranh Giới Kiến Trúc

- **Chốt rõ `framework`** ngay Pha 1 (lưu tại `.agents/fe-profile.json`): `react-vite` | `nextjs` | `angular`. Không trộn pattern sai framework (vd. dùng `useEffect` fetch tay thay vì RSC/TanStack Query, hoặc dùng NgModules cũ trong dự án Angular Standalone mới).
- **Tổ chức theo Feature (`features/<domain>/`)**: Gom component, hooks/store/signals, types và tests theo miền nghiệp vụ; `shared/` chỉ chứa UI primitive, `api-client` và utility dùng chung từ 2 feature trở lên (`shared/` không import ngược từ `features/`).
- **Tách tầng UI vs Data/API**: Component hiển thị không gọi trực tiếp `fetch`/`axios`/`HttpClient` rải rác; mọi lời gọi đi qua `api-client` + tầng server-state (TanStack Query / Next.js Server Components & Actions / Angular Services + Signals).

## 2. Type Safety, API Contracts & Phạm Vi Cô Lập (`tenancyMode`)

- **TypeScript `strict: true`**: Cấm `any` bừa bãi, cấm `@ts-ignore` che lỗi compile; validate dữ liệu từ mạng/URL/form ở ranh giới bằng schema (`Zod`/`Valibot` hoặc Typed Reactive Forms).
- **Bám sát `tenancyMode` thực tế của Backend** (`single-tenant` | `user-scoped` | `multi-tenant` | `service-public`): **Không tự bịa** `WorkspaceSwitcher` hay route `/workspaces/:id` nếu Backend không phải Multi-Tenant; đồng bộ chính xác URL, HTTP method, camelCase DTO, enum và lỗi RFC 7807 (`ProblemDetails`).

## 3. Bảo Mật Frontend & Bí Mật

- **Bí mật tuyệt đối sạch**: Không bao giờ đặt API key riêng tư, client secret, connection string hay token nhạy cảm vào `VITE_*`, `NEXT_PUBLIC_*`, `environment.ts` hay bundle trình duyệt.
- **Chống XSS & Open Redirect**: Cấm `dangerouslySetInnerHTML`, `innerHTML`, `bypassSecurityTrustHtml` hoặc `href={untrustedUrl}` (`javascript:`) khi chưa sanitize bằng thư viện chuẩn (`DOMPurify`).
- **Auth & CSRF**: Ưu tiên `HttpOnly` Cookie + CSRF (`X-XSRF-TOKEN`) thay vì lưu long-lived JWT trong `localStorage`; khi chuyển user/tenant/logout phải xóa sạch client cache (TanStack Query / Store / Signals).
- **Next.js Server Boundary**: Mọi Server Action và Route Handler là endpoint công khai — bắt buộc kiểm tra session/quyền và validate đầu vào **bên trong** từng action; không truyền object DB/secret từ Server Component sang `'use client'` Component.

## 4. Responsive, Accessibility & Chống Rò Rỉ Tài Nguyên

- **Desktop & Mobile (`320px–390px`) ngay từ đầu**: Không tràn ngang, touch target >= `40–44px`, hỗ trợ safe-area, đầy đủ trạng thái `loading` / `empty` / `error` / `permission-denied`.
- **Accessibility (WCAG 2.1 AA)**: Dùng HTML ngữ nghĩa (`button`, `a`, `label`, `dialog`), điều hướng bàn phím đầy đủ, focus trap ở modal, độ tương phản rõ ràng.
- **Dọn tài nguyên & Hiệu năng**: Luôn hủy `AbortController`, `EventListener`, `setInterval`, WebSocket/SignalR listener và RxJS subscription (`takeUntilDestroyed`); tách bundle theo route (`lazy`).

## 5. Trung Thực Khi Kiểm Chứng (6 Mức)

Tách rõ mức bằng chứng đã chạy thật: **Typecheck (`tsc --noEmit`)**, **Lint/Format**, **Unit & Component Tests**, **Production Build (+ Bundle)**, **API Contract Parity**, **Runtime Browser E2E (Playwright Desktop + Mobile 390px)**. Phần chưa chạy ghi rõ `Not run`.

## 6. Tự Động Định Tuyến Agent Sau Khi Sửa Code

| Đường dẫn / Loại file vừa sửa | Agent tự gọi |
|---|---|
| `*.ts`, `*.tsx`, `*.js`, `*.jsx`, `*.html`, `*.css`, `*.scss` | `fe-security-code-reviewer` + `fe-qa-e2e-verifier` |
| `api/`, `api-client/`, `services/`, `contracts/`, `types/`, `actions/`, `queries/` | Thêm `fe-contract-guardian` |
| `Dockerfile*`, `nginx/`, `.github/`, `docker-compose*` | Thêm `fe-devops-release` |
| Thay đổi lớn về bundle, danh sách dài, animation, landing SEO *(On-demand)* | Có thể gọi thêm `fe-performance-a11y-auditor` |
| Chỉ sửa `.md` / comment / hỏi đáp thuần | Bỏ qua, không gọi agent kiểm định |

## 7. Phân Tầng Model Chính & Phụ (`agy` — đồng bộ từ `hooks/model-routing.json`)

Nguồn cấu hình chuẩn nằm tại [hooks/model-routing.json](../hooks/model-routing.json) (mặc định profile `cross-family`, luật `save-credits`; override qua `~/.gemini/config/fe-factory-models.json`, `.agents/fe-model-routing.json` hoặc tag prompt `[gemini-only]` / `[budget]` / `[use-fallback]` / `[allow-ai-credits]`).

| Vai trò / Agent | `invoke_subagent` | Model chính (`agy` Swarm) | Model phụ / Fallback |
|---|---|---|---|
| **Coordinator** *(Phiên chính)* | — | `Orchestrator (Neon)` | `Orchestrator (Carbon)` → `Gemini 4 Neon (XHigh)` → `Claude Sonnet 5.5 (High)` |
| `fe-architect` (`fe-arch`) | `pro` | `Gemini 4 Carbon (High)` | `Claude Opus 5.5 (High)` → `Gemini 4 Neon (XHigh)` |
| `fe-security-code-reviewer` (`fe-reviewer`) | `pro` | `Claude Opus 5.5 (High)` | `Gemini 4 Carbon (High)` → `Claude Sonnet 5.5 (High)` |
| `fe-ui-engineer` (`fe-ui`) | `inherit` | `Claude Sonnet 5.5 (High)` | `Gemini 4 Neon (High)` → `Gemini 4 Neon (Medium)` |
| `fe-state-api-engineer` (`fe-state`) | `inherit` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Neon (High)` |
| `fe-product-analyst` (`fe-analyst`) | `inherit` | `Gemini 4 Neon (High)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)` |
| `fe-contract-guardian` (`fe-contract`) | `inherit` | `Claude Sonnet 5.5 (Medium)` | `Gemini 4 Neon (High)` → `Gemini 4 Hydrogen (XHigh)` |
| `fe-qa-e2e-verifier` (`fe-qa`) | `flash` | `Gemini 4 Hydrogen (High)` | `Gemini 4 Neon (Medium)` → `Claude Sonnet 5.5 (Low)` |
| `fe-performance-a11y-auditor` (`fe-perf`, *On-demand*) | `pro` | `Gemini 4 Neon (XHigh)` | `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)` |
| `fe-devops-release` (`fe-devops`, *On-demand*) | `flash` | `Gemini 4 Hydrogen (High)` | `Gemini 4 Neon (Medium)` → `Claude Sonnet 5.5 (Low)` |

*Quy tắc Swarm:* Gọi `swarm{action:"models", all:true}` trước khi `add`; khi quota thường về `0` (chế độ `save-credits`) hoặc lỗi capacity, chuyển sang Model phụ hoặc đổi nóng bằng `swarm{action:"model"}` giữ nguyên ngữ cảnh. Không thêm `model:` vào frontmatter `agents/*.md`.

## 8. Adversarial Debate, Hands-Off & Auto-Wave

Mặc định **BẬT (`ON`)** (đọc chung cấu hình `~/.gemini/config/product-factory-mode.json` / `.agents/factory-mode.json` / tag prompt `[manual-gates]` / `[approve-plan]` / `[hands-off]` / `[debate-off]`):
- **Phản biện 4 cực:** `fe-product-analyst` (UX/states) ↔ `fe-architect` (kiến trúc/rendering) ↔ `fe-security-code-reviewer` (Red-Team XSS/SSR/Secrets) ↔ `fe-contract-guardian` + `fe-qa-e2e-verifier` (contract/test/E2E), tối đa `2` vòng tranh biện mỗi cửa trước `[ruling]`.
- **4 điểm dừng cứng:** vượt `maxAutoFixRounds` (`3`), thiếu quyết định nghiệp vụ/thiết kế cốt lõi, thiếu API/secret/runtime thật, hoặc trước deploy production / push remote.
