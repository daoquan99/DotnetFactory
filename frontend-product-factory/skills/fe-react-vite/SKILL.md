---
name: fe-react-vite
description: >-
  Use this skill when building or refactoring React + Vite SPAs using React 19, TypeScript strict,
  TanStack Query for server state, clean client state (Zustand/Context), route code-splitting,
  forms with Zod, and Vitest + React Testing Library.
---

# Phát Triển Ứng Dụng React + Vite (SPA Hiện Đại)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md), [fe-api-contract-state](../fe-api-contract-state/SKILL.md) và [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Tách Rạch Ròi Server State vs Client State

- **Server State → TanStack Query (`@tanstack/react-query`)**:
  - **Cấm** tự viết `useEffect` + `useState` để fetch API (gây race condition, mất cache, double-fetch trong StrictMode).
  - Tập trung `queryKeys` theo factory từng feature (`orderKeys.list(filters)`, `orderKeys.detail(id)` — chỉ gắn `tenantId` vào key khi `tenancyMode = multi-tenant`); chuyển user/logout gọi `queryClient.clear()`.
  - Mọi mutation cấu hình rõ `onSuccess` invalidate đúng key hoặc optimistic update kèm rollback `onError`.
- **Client / UI State**:
  - Trạng thái cục bộ giữ trong `useState` / `useReducer` gần nơi dùng nhất; trạng thái filter/tab/pagination nên đồng bộ qua **URL search params** (share link & Back/Forward chuẩn).
  - Chỉ dùng Zustand / Context cho global UI state thật sự (theme, sidebar, auth session snapshot) — không nhồi dữ liệu API vào Redux/Zustand thủ công.

## 2. Component Hygiene, Routing & Code-Splitting

- Giữ component ngắn gọn, tách custom hook cho logic phức tạp; truyền `AbortSignal` từ TanStack Query xuống `api-client` để hủy request khi unmount/đổi filter.
- Tránh các lỗi kinh điển của React: không dùng array index làm `key` cho danh sách có thêm/xóa/sort; không tạo derived state thừa bằng `useEffect` (tính trực tiếp trong render hoặc `useMemo` khi thật sự nặng); dọn `EventListener`/`setInterval`/WebSocket trong hàm cleanup của `useEffect`.
- **Code-Splitting**: Lazy-load từng route lớn bằng `React.lazy(...)` + `<Suspense>` + `<ErrorBoundary>` phân vùng (lỗi 1 widget không làm trắng cả trang).
- **Forms**: Dùng `react-hook-form` + `@hookform/resolvers/zod` để validate cùng 1 schema Zod, hiển thị lỗi từng field và giữ nguyên dữ liệu khi submit fail.

## 3. Cấu Hình Vite & Kiểm Chứng

- Dùng `import.meta.env.VITE_*` qua module `env.ts` đã validate; cấu hình proxy dev gọn trong `vite.config.ts`, bật chunk splitting hợp lý cho vendor nặng (chart/editor) nếu bundle phình to.
- **Kiểm chứng bắt buộc**:
  1. `tsc --noEmit` & ESLint/Biome sạch lỗi.
  2. **Vitest + React Testing Library**: Test theo hành vi người dùng (`getByRole`/`getByLabelText`, không test chi tiết internal state), phủ happy path, loading/empty/error state, validation form và quyền hạn.
  3. `npm run build` (`vite build`) pass sạch và kiểm tra dung lượng chunk.
