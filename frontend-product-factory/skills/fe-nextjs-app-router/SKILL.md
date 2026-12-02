---
name: fe-nextjs-app-router
description: >-
  Use this skill when building or maintaining Next.js App Router applications with strict React
  Server Components vs Client Components boundaries, secure Server Actions, caching/revalidation,
  Route Handlers, middleware/auth, SEO metadata, and Vitest/Playwright verification.
---

# Phát Triển Ứng Dụng Next.js (App Router)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md), [fe-api-contract-state](../fe-api-contract-state/SKILL.md) và [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Ranh Giới Server Components (RSC) vs `'use client'`

- **Server Component mặc định**: Chỉ đặt `'use client'` ở **leaf component** thật sự cần tương tác trình duyệt (`useState`, `useEffect`, event handler, browser API). Không đặt `'use client'` ở root layout hay page lớn làm đẩy toàn bộ dependency xuống client bundle.
- **Chống rò dữ liệu & mã server xuống trình duyệt**:
  - Cài/dùng `import 'server-only'` cho mọi module truy cập DB, secret env hoặc internal backend token.
  - **Không truyền nguyên ORM entity/object đầy đủ** từ Server Component sang Client Component — chỉ serialize đúng DTO tối thiểu cần hiển thị (tránh rò cột ẩn vào RSC payload HTML!).
  - Biến môi trường không có `NEXT_PUBLIC_` chỉ đọc ở Server Component / Server Action / Route Handler.

## 2. Bảo Mật Server Actions & Route Handlers

- **Mọi Server Action (`'use server'`) là một HTTP POST endpoint công khai** — không bao giờ giả định UI đã ẩn nút là an toàn:
  1. Xác thực session + quyền hạn (và owner/`<TenantKey>` đúng `tenancyMode`) **bên trong** từng Server Action và Route Handler.
  2. Validate toàn bộ input bằng **Zod** trước khi xử lý; trả kết quả có cấu trúc (`{ ok, data, error }`) thay vì ném raw stacktrace ra client.
  3. Sau mutation, gọi đúng `revalidatePath(...)` hoặc `revalidateTag(...)` để đồng bộ cache.
- Dùng `next/navigation` (`redirect`, `notFound`) bên ngoài khối `try/catch` (vì Next.js ném control-flow error nội bộ).

## 3. Caching, Streaming, SEO & Assets

- Nắm rõ chiến lược render cho từng trang (Static / Dynamic / ISR `revalidate`); bọc các vùng fetch độc lập bằng `<Suspense fallback={<Skeleton />}>` và `loading.tsx` / `error.tsx` / `not-found.tsx`.
- Khai báo `generateMetadata` (title, description, OpenGraph, canonical) cho trang public/SEO; dùng `next/image` (kèm `sizes`/`priority` cho LCP image) và `next/font` để chống CLS.
- Middleware (`middleware.ts` / `proxy.ts`) giữ cực nhẹ (chỉ kiểm tra cookie/redirect/header bảo mật); không gọi truy vấn DB nặng trong middleware và **luôn xác minh quyền lại ở Data Access Layer** (không dựa duy nhất vào middleware).

## 4. Kiểm Chứng

1. `tsc --noEmit`, `next lint`, unit/component tests (Vitest/Jest).
2. `next build` bắt buộc pass sạch (phát hiện lỗi RSC boundary, async `params`/`searchParams`, static/dynamic conflict).
3. Kiểm tra runtime với Playwright (`fe-qa-e2e-verifier`): SSR HTML sạch không hydration mismatch, luồng auth/Server Action và responsive desktop + mobile `390px`.
