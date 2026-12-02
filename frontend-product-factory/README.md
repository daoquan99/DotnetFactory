# Frontend Product Factory

Bộ **Plugin + 8 Skills + Rules + 7 Core / 2 On-Demand Full-SDLC AI Agents** tái sử dụng được cho các hệ thống **Frontend hiện đại** — hỗ trợ **React + Vite**, **Next.js (App Router)** và **Modern Angular (Standalone + Signals)**, hoạt động độc lập hoặc song song với `dotnet-product-factory` (tương thích Antigravity, Claude Code & Codex CLI).

## Cấu trúc thư mục

- [plugin.json](./plugin.json) — Manifest Antigravity Plugin (`v1.0.0`).
- [hooks.json](./hooks.json) + [fe-intent-auto-orchestrator.ps1](./hooks/fe-intent-auto-orchestrator.ps1) + [fe-post-code-router.ps1](./hooks/fe-post-code-router.ps1) + [model-routing.json](./hooks/model-routing.json) — Hook `PreInvocation` tự nhận diện `framework` (`react-vite` | `nextjs` | `angular`) từ `angular.json` / `next.config.*` / `vite.config.*` / `.agents/fe-profile.json` / prompt và bơm bảng Model chính/phụ (`cross-family` / `gemini-only` / `budget`); hook `PostToolUse` + `Stop` tự định tuyến agent kiểm định khi sửa file FE (không xung đột với file `.cs` của `dotnet-product-factory`).
- [rules/AGENTS.md](./rules/AGENTS.md) — Bộ bất biến kiến trúc Frontend (Feature-sliced, TypeScript strict, XSS/CSRF/SSR security, responsive 320px+, WCAG a11y, model routing).
- `skills/` — 8 kỹ năng kỹ thuật:
  - [fe-architecture-bootstrap](./skills/fe-architecture-bootstrap/SKILL.md) — Khởi tạo workspace FE chuẩn (TS strict, lint/format, env hygiene, design tokens, `.agents/fe-profile.json`).
  - [fe-react-vite](./skills/fe-react-vite/SKILL.md) — React 19, Vite, TanStack Query/Router, Zustand, code-splitting, Vitest + Testing Library.
  - [fe-nextjs-app-router](./skills/fe-nextjs-app-router/SKILL.md) — Next.js App Router, RSC vs `'use client'`, Server Actions security, caching/revalidation, SEO/Metadata.
  - [fe-angular-modern](./skills/fe-angular-modern/SKILL.md) — Angular Standalone Components, Signals + RxJS interop (`takeUntilDestroyed`), `OnPush`, Typed Reactive Forms, Functional Guards/Interceptors.
  - [fe-api-contract-state](./skills/fe-api-contract-state/SKILL.md) — Typed `api-client`, Zod/Valibot runtime validation, Cookie+CSRF/Bearer auth, ProblemDetails mapping, flexible `tenancyMode`.
  - [fe-responsive-a11y-ui](./skills/fe-responsive-a11y-ui/SKILL.md) — Responsive Desktop + Mobile (`320px–390px`), WCAG 2.1 AA, keyboard/focus, loading/empty/error states.
  - [fe-testing-verification](./skills/fe-testing-verification/SKILL.md) — Quy trình kiểm chứng 6 mức (Typecheck, Lint, Unit/Component, Build/Bundle, Contract Parity, Playwright E2E).
  - [fe-sdlc-orchestrator](./skills/fe-sdlc-orchestrator/SKILL.md) — Điều phối 4 Pha + Phản biện đối trọng + Hands-Off/Auto-Wave.
- `agents/` — 7 core agents + 2 on-demand specialists:
  - Pha 1 (Spec & Kiến trúc): [fe-product-analyst](./agents/fe-product-analyst.md), [fe-architect](./agents/fe-architect.md)
  - Pha 2 (Thi công): [fe-ui-engineer](./agents/fe-ui-engineer.md), [fe-state-api-engineer](./agents/fe-state-api-engineer.md)
  - Pha 3 (Kiểm định độc lập — Read-only): [fe-security-code-reviewer](./agents/fe-security-code-reviewer.md), [fe-contract-guardian](./agents/fe-contract-guardian.md), [fe-qa-e2e-verifier](./agents/fe-qa-e2e-verifier.md), cùng chuyên gia *On-demand* [fe-performance-a11y-auditor](./agents/fe-performance-a11y-auditor.md)
  - Pha 4 (Đóng gói & Phát hành — *On-demand*): [fe-devops-release](./agents/fe-devops-release.md)

## Cài đặt & Sử dụng

### 1. Dùng làm Plugin toàn máy cho Antigravity
Sao chép (hoặc symlink) thư mục `frontend-product-factory/` vào `~/.gemini/config/plugins/frontend-product-factory`. Có thể bật song song với `dotnet-product-factory` mà không xung đột hook hay tên agent/skill.

### 2. Cấu hình nhanh theo dự án (tùy chọn)
Tạo `.agents/fe-profile.json` tại root dự án FE:
```json
{
  "framework": "react-vite",
  "tenancyMode": "single-tenant",
  "styling": "tailwind"
}
```
Hoặc ghi đè ngay trong prompt bằng tag: `[react-vite]` | `[nextjs]` | `[angular]`, `[single-tenant]` | `[user-scoped]` | `[multi-tenant]`, `[gemini-only]` | `[budget]` | `[use-fallback]`.
