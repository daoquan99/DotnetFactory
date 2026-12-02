---
name: fe-angular-modern
description: >-
  Use this skill when building or modernizing Angular applications (v18/19+) using Standalone
  Components, Signals with RxJS interop, OnPush change detection, Typed Reactive Forms,
  Functional Guards/Interceptors, lazy routes, and Angular/Playwright testing.
---

# Phát Triển Ứng Dụng Angular Hiện Đại (Standalone + Signals)

Đọc [rules/AGENTS.md](../../rules/AGENTS.md), [fe-api-contract-state](../fe-api-contract-state/SKILL.md) và [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Kiến Trúc Modern Angular (Không Dùng Pattern Cũ)

- **Standalone Components làm chuẩn**: Không tạo `NgModule` mới trừ khi bảo trì module legacy có chủ đích; ưu tiên `inject()` function và control flow mới (`@if`, `@for (...; track item.id)`, `@switch`, `@defer`).
- **Tách Smart Container vs Dumb Presentational Components**:
  - Đặt `changeDetection: ChangeDetectionStrategy.OnPush` mặc định cho mọi component.
  - Component presentational chỉ nhận `input()` / `input.required()` và phát `output()` (signal-based I/O), không inject `HttpClient` trực tiếp.
- **Routing & Lazy Loading**: Tách route từng feature bằng `loadComponent` / `loadChildren` trong `app.routes.ts`; dùng Functional Guards (`CanActivateFn`) và Functional Interceptors (`HttpInterceptorFn`).

## 2. Signals + RxJS Interop & Chống Memory Leak *(cập nhật chuẩn `angular/skills` MIT)*

- **State bằng Signals**: Dùng `signal()`, `computed()`, `linkedSignal()` (state phụ thuộc có thể ghi), `resource()` / `httpResource()` cho dữ liệu bất đồng bộ reactive, và Signal Queries (`viewChild()`, `contentChild()`); hạn chế dùng `effect()` để mutate state dây chuyền (chỉ dùng `afterRenderEffect` cho DOM bên thứ ba).
- **Error Boundary & Lazy Views**: Tận dụng `@defer` cho lazy-load block nặng ngay trong template và `@boundary`/`@error` (Angular mới) để khoanh vùng lỗi render cục bộ.
- **RxJS Interop an toàn**:
  - Dùng `HttpClient` + RxJS cho luồng async phức tạp (`switchMap` cho search, `exhaustMap` cho submit chống double-click, `debounceTime` + `distinctUntilChanged`), chuyển sang UI bằng `toSignal()` hoặc `async` pipe.
  - **Chống leak subscription**: Mọi `.subscribe(...)` thủ công trong component/directive **bắt buộc** gắn `.pipe(takeUntilDestroyed())` (hoặc `DestroyRef`).
  - Tránh gọi method nặng trực tiếp trong template HTML (chuyển sang `computed()` hoặc pure `Pipe`).

## 3. Forms, Accessibility (Angular Aria), Auth & Bảo Mật Angular

- **Forms theo phiên bản Angular**: Kiểm tra version thực tế của dự án — ưu tiên **Signal Forms** trên dự án Angular v22+ mới; dùng **Typed Reactive Forms** (`NonNullableFormBuilder`, `FormGroup<T>`) cho Angular v18–21 hoặc dự án đang dùng Reactive Forms; dùng **Angular Aria** headless primitives cho các pattern phức tạp (Accordion, Combobox, Listbox, Tabs, Menu, Tree, Grid).
- Đặt auth/CSRF/error handling tập trung trong `HttpInterceptorFn` (ví dụ đính kèm `withCredentials: true`, xử lý `401` refresh một lần không lặp vô hạn, xóa state/cache khi logout hoặc đổi user/tenant).
- **Chống XSS**: Tin tưởng cơ chế sanitization mặc định của Angular; **cấm** gọi `DomSanitizer.bypassSecurityTrustHtml` / `bypassSecurityTrustUrl` với dữ liệu từ người dùng chưa sanitize (`DOMPurify`).
- Không lưu secret vào `src/environments/environment*.ts` (tất cả được build vào bundle JS công khai).

## 4. Kiểm Chứng

1. `ng build` (hoặc `npm run build` ở cấu hình production) kiểm tra strict template type-checking (`strictTemplates: true`), bundle budget trong `angular.json`.
2. Unit/Component test (Vitest / Jest) dùng `TestBed`, **Component Harnesses** và **`RouterTestingHarness`** cho Services, Interceptors, Guards, Forms và Navigation.
3. Playwright E2E (`fe-qa-e2e-verifier`) cho luồng chính trên desktop & mobile `390px`.
