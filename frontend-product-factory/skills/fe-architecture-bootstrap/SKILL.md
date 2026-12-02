---
name: fe-architecture-bootstrap
description: >-
  Use this skill when bootstrapping a new Frontend repository or app (React + Vite, Next.js App
  Router, or Modern Angular) with strict TypeScript, feature-sliced boundaries, linting/formatting,
  safe env validation, design tokens, and .agents/fe-profile.json.
---

# Bootstrap Kiến Trúc Frontend (React / Next.js / Angular)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md) và nạp thêm đúng 1 skill framework tương ứng ([fe-react-vite](../fe-react-vite/SKILL.md), [fe-nextjs-app-router](../fe-nextjs-app-router/SKILL.md), hoặc [fe-angular-modern](../fe-angular-modern/SKILL.md)).

## 1. Chốt Profile & Cấu Trúc Thư Mục Sạch

- Ghi `.agents/fe-profile.json` chốt rõ `framework` (`react-vite` | `nextjs` | `angular`), `tenancyMode` (`single-tenant` | `user-scoped` | `multi-tenant` | `service-public`), `styling` (`tailwind` | `css-modules` | `scss`) và `packageManager` (`pnpm` | `npm`).
- Tổ chức theo **Feature-Sliced gọn nhẹ** (không over-engineer thành 7 lớp thừa):
  - `src/app/` — App shell, router, providers, global styles & error boundary.
  - `src/features/<domain>/` — UI components, hooks/signals/store, API calls, Zod schemas, tests của đúng miền đó.
  - `src/shared/` — UI primitives (`Button`, `Dialog`, `Input`), `api-client`, formatters, design tokens. **`shared/` tuyệt đối không import ngược từ `features/`**.
- **Path alias rõ ràng** (`@/*` → `src/*`), cấm import tương đối sâu `../../../../`.

## 2. TypeScript Strict, Lint & Env Hygiene

- Bật trong `tsconfig.json`: `"strict": true`, `"noUncheckedIndexedAccess": true`, `"noImplicitOverride": true`, `"isolatedModules": true`.
- Cài sẵn công cụ kiểm chất lượng (ESLint + Prettier hoặc Biome) với script chuẩn trong `package.json`: `typecheck`, `lint`, `test`, `build`, `test:e2e`.
- **Quản lý biến môi trường an toàn**:
  - Tạo `.env.example` chỉ chứa placeholder public không nhạy cảm (`VITE_API_BASE_URL`, `NEXT_PUBLIC_APP_URL`).
  - Validate biến môi trường lúc khởi động (Zod/runtime check) để báo lỗi rõ ràng thay vì `undefined` âm thầm.
  - Tuyệt đối không đưa secret, private key hay internal DB URL vào biến public.

## 3. Design Tokens & Responsive Shell

- Khai báo ngay CSS custom properties (`--color-*`, `--space-*`, `--radius-*`, font scale) và viewport meta hỗ trợ safe-area; dựng sẵn layout shell (header/nav/sidebar thu gọn thành drawer hoặc bottom nav trên mobile `320px–390px`).

## 4. Kiểm chứng sau Bootstrap

1. Chạy `typecheck`, `lint`, `test` (tối thiểu 1 smoke test thật) và `build` production pass sạch không warning nghiêm trọng.
2. Kiểm tra `git status` chắc chắn `.env.local` nằm trong `.gitignore` và không có secret nào bị commit.
