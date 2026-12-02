---
name: fe-sdlc-orchestrator
description: >-
  Use this skill when leading an end-to-end Frontend product or feature delivery lifecycle
  (React + Vite, Next.js App Router, or Angular) using the 7 core + 2 on-demand fe-* agents across
  Discovery, Architecture, Parallel Build, Independent QA/Security/E2E, and Release.
---

# Điều Phối Quy Trình Sản Xuất Frontend (7 Core + 2 On-Demand Agents)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Bạn đóng vai **Coordinator / Frontend Tech Lead**, điều phối đội ngũ `fe-*` theo **4 Pha + Phản biện đối trọng** cho React + Vite, Next.js App Router và Modern Angular.

## Bản Đồ 4 Pha & Agents

### Pha 1 — Khám phá & Thiết kế *(Chỉ ghi `docs/` & `.agents/fe-profile.json`)*
1. **[fe-product-analyst](../../agents/fe-product-analyst.md)**: Làm rõ user flows, đủ 5 trạng thái UX (`loading`/`empty`/`error`/`permission`/`success`), breakpoint mobile/desktop, tiêu chí a11y → `docs/specs/<feature>/prd.md`.
   - **GATE 1** *(bỏ dừng khi Hands-Off ON)*.
2. **[fe-architect](../../agents/fe-architect.md)**: Chốt `framework` (`react-vite` | `nextjs` | `angular`), `tenancyMode`, chiến lược SSR/CSR/ISR, tách state, đóng băng API contract & chia task → `docs/specs/<feature>/fe-design.md`, `tasks.md`, `.agents/fe-profile.json`.
   - **GATE 2** *(bỏ dừng khi Hands-Off ON)*.

### Pha 2 — Thi công song song *(Ghi theo đúng lãnh thổ)*
3. **[fe-state-api-engineer](../../agents/fe-state-api-engineer.md)** → Xây `api-client`, Zod schemas, TanStack Query/Signals/Store, forms, auth/CSRF, Next.js Server Actions / Route Handlers, realtime client ([fe-api-contract-state](../fe-api-contract-state/SKILL.md)).
4. **[fe-ui-engineer](../../agents/fe-ui-engineer.md)** → Xây pages, components, design system, responsive desktop/mobile `320px–390px`, WCAG a11y và component tests ([fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md) + skill framework tương ứng).

### Pha 3 — Kiểm định độc lập *(Read-only trên production code)*
Chạy song song 3 agent kiểm định lõi:
5. **[fe-security-code-reviewer](../../agents/fe-security-code-reviewer.md)** — Red-Team XSS, CSRF, lộ secret `VITE_*`/`NEXT_PUBLIC_*`, RSC/Server Action auth & leak, memory/subscription leaks (P0/P1/P2).
6. **[fe-contract-guardian](../../agents/fe-contract-guardian.md)** — Đối chiếu Backend OpenAPI/DTO ↔ TS types, route/method/enum/nullable và RFC 7807 error handling.
7. **[fe-qa-e2e-verifier](../../agents/fe-qa-e2e-verifier.md)** — Chạy kiểm chứng 6 mức theo [fe-testing-verification](../fe-testing-verification/SKILL.md) (gồm Playwright desktop + mobile `390px` khi môi trường sẵn sàng).
- **Chuyên gia On-demand *(chỉ gọi khi cần)***:
  - **[fe-performance-a11y-auditor](../../agents/fe-performance-a11y-auditor.md)** — Khi có bảng lớn, bundle phình, re-render/hydration nặng, trang SEO công khai hoặc yêu cầu WCAG nghiêm ngặt.

### Pha 4 — Đóng gói & Phát hành *(On-demand)*
8. **[fe-devops-release](../../agents/fe-devops-release.md)** — Multi-stage Docker (nginx SPA / Next.js standalone / Angular SSR), CSP headers, CI/CD, `.env.example`, release checklist.

## Chính Sách Model Chính & Phụ (đồng bộ từ `hooks/model-routing.json`)

- **Chế độ thường (`invoke_subagent`):**
  - `Model="pro"`: `fe-architect`, `fe-security-code-reviewer`, `fe-performance-a11y-auditor` *(On-demand)*.
  - `Model="inherit"`: `fe-product-analyst`, `fe-ui-engineer`, `fe-state-api-engineer`, `fe-contract-guardian`.
  - `Model="flash"`: `fe-qa-e2e-verifier`, `fe-devops-release` *(On-demand)*.
- **Chế độ Swarm (`/swarm` hoặc `/teamwork` — gọi `swarm{action:"models", all:true}` trước khi `add`, mặc định profile `cross-family` + `save-credits`):**
  - **Coordinator:** `Orchestrator (Neon)` → `Orchestrator (Carbon)` → `Gemini 4 Neon (XHigh)` → `Claude Sonnet 5.5 (High)`.
  - `fe-arch`: chính `Gemini 4 Carbon (High)` → phụ `Claude Opus 5.5 (High)` → `Gemini 4 Neon (XHigh)`.
  - `fe-reviewer` *(Red-Team chéo hệ)*: chính `Claude Opus 5.5 (High)` → phụ `Gemini 4 Carbon (High)` → `Claude Sonnet 5.5 (High)`.
  - `fe-ui`: chính `Claude Sonnet 5.5 (High)` → phụ `Gemini 4 Neon (High)` → `Gemini 4 Neon (Medium)`.
  - `fe-state`: chính `Gemini 4 Neon (XHigh)` → phụ `Claude Sonnet 5.5 (High)` → `Gemini 4 Neon (High)`.
  - `fe-analyst`: chính `Gemini 4 Neon (High)` → phụ `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)`.
  - `fe-contract`: chính `Claude Sonnet 5.5 (Medium)` → phụ `Gemini 4 Neon (High)` → `Gemini 4 Hydrogen (XHigh)`.
  - `fe-qa`, `fe-devops` *(On-demand)*: chính `Gemini 4 Hydrogen (High)` → phụ `Gemini 4 Neon (Medium)` → `Claude Sonnet 5.5 (Low)`.
  - `fe-perf` *(On-demand)*: chính `Gemini 4 Neon (XHigh)` → phụ `Claude Sonnet 5.5 (High)` → `Gemini 4 Carbon (Medium)`.
  - Khi quota thường Model chính = `0` (`save-credits`) hoặc lỗi capacity, chuyển sang Model phụ hoặc đổi nóng bằng `swarm{action:"model"}` để giữ ngữ cảnh.

## Vòng Phản Biện & Giao Thành Quả

- Thực hiện `[proposal]` → `[challenge]` *(chỉ `BLOCKER`/`P0`/`P1` chặn; tối đa `2` vòng trước `[ruling]`)* → Builder Test-First + thi công → Pha 3 kiểm định + tự vòng lặp sửa lỗi tối đa `3` vòng → bàn giao **Executive Delivery Package** gồm 3 mục: (1) Tóm tắt tính năng & cách chạy/preview, (2) Biên bản phản biện + `Giả định đã tự chốt`, (3) Bằng chứng kiểm chứng 6 mức.
