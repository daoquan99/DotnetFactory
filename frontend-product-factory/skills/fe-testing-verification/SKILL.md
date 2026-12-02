---
name: fe-testing-verification
description: >-
  Use this skill when selecting scoped Frontend verification commands (typecheck, lint, Vitest/Jest,
  production build, bundle audit, Playwright E2E) and writing honest 6-level QA verification reports.
---

# Kiểm Chứng Frontend Đúng Phạm Vi & Báo Cáo Trung Thực (6 Mức)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Chạy đủ kiểm chứng theo phạm vi sửa đổi và báo cáo trung thực phần nào chạy thật, phần nào chưa chạy.

## 1. Ma Trận Chọn Lệnh Kiểm Chứng

| Phạm vi thay đổi | Lệnh tối thiểu cần chạy |
|---|---|
| Sửa logic / hook / service / store / Zod schema | `typecheck` (`tsc --noEmit`) + `lint` + unit test (Vitest/Jest) |
| Sửa UI component / form / CSS / Tailwind | `typecheck` + `lint` + component test (Testing Library) + `build` |
| Sửa `api-client` / DTO / Server Action / Route | `typecheck` + unit test API client/mock + đối chiếu contract qua `fe-contract-guardian` + `build` |
| Sửa routing / layout / auth / màn hình chính | Toàn bộ lệnh trên + **Playwright E2E** trên Desktop (`1280×800`) và Mobile (`390×844`) |
| Sửa `Dockerfile` / `nginx` / CI YAML | Kiểm tra cú pháp YAML/config + `build` production |
| Chỉ sửa `.md` / comment | Kiểm tra link/frontmatter, `git diff`; không chạy E2E thừa |

## 2. Quy Tắc Kiểm Chứng Bắt Buộc

- **Chống test giả (Anti-Over-Mocking)**: Component test ưu tiên truy vấn theo accessibility role/label (`getByRole`, `getByLabelText`) và mô phỏng API ở biên mạng (MSW / mock HTTP client), không mock sạch component con để test luôn xanh rỗng.
- **Không tự sửa source code khi đóng vai QA/Reviewer**: Nếu chạy trong vai `fe-qa-e2e-verifier` hoặc `fe-security-code-reviewer`, chỉ chạy lệnh, chụp nguyên văn lỗi đầu tiên và giao Builder sửa.
- **Trung thực môi trường E2E**: Nếu thiếu Playwright browser hoặc dev/preview server chưa dựng được, ghi rõ `Not run (lý do cụ thể)` — tuyệt đối không báo pass E2E khi mới chạy `npm run build`.

## 3. Mẫu Báo Cáo Kiểm Chứng Chuẩn (6 Mức)

Mọi báo cáo kết thúc phải tách rõ 6 mức (mức chưa chạy ghi `Not run`):
1. **Typecheck (`tsc --noEmit`)**: pass/fail, số lỗi.
2. **Lint & Format**: ESLint/Biome pass/fail.
3. **Unit & Component Tests**: số spec pass / fail / skip + thời gian chạy.
4. **Production Build & Bundle**: `vite build` / `next build` / `ng build` pass/fail + cảnh báo chunk/budget (nếu có).
5. **API Contract Parity**: route, DTO, enum, error mapping khớp Backend / OpenAPI.
6. **Runtime Browser E2E (Playwright)**: kịch bản đã chạy thật trên Desktop (`1280×800`) & Mobile (`390×844`), kiểm tra console error = 0, network `5xx` = 0, `scrollWidth <= innerWidth` (hoặc ghi rõ `Not run`).
