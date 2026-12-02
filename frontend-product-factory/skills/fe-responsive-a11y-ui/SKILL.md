---
name: fe-responsive-a11y-ui
description: >-
  Use this skill when designing or auditing responsive desktop and mobile UI (320px-390px+),
  WCAG 2.1 AA accessibility, semantic HTML, keyboard navigation, focus management, loading/empty/error
  UX states, and Core Web Vitals (LCP, CLS, INP).
---

# Responsive UI, Accessibility (WCAG 2.1 AA) & UX States

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Mọi màn hình phải dùng mượt từ điện thoại nhỏ (`320px–390px`) đến màn hình desktop rộng mà không vỡ bố cục và không bỏ sót người dùng bàn phím.

## 1. Responsive Mobile-First & Layout An Toàn

- **Chống tràn ngang tuyệt đối**: Ở `320px` và `390px`, đảm bảo `document.documentElement.scrollWidth <= window.innerWidth`.
- **Touch Target & Safe Area**: Nút bấm, link hành động, ô checkbox/icon button trên mobile có vùng chạm tối thiểu `40×44px`; xử lý `env(safe-area-inset-bottom)` cho sticky footer/bottom bar và dùng `100dvh` thay vì `100vh` (tránh bị thanh địa chỉ trình duyệt mobile che mất).
- **Bảng dữ liệu & Form trên Mobile**: Bảng nhiều cột chuyển sang card list gọn hoặc container cuộn ngang rõ ràng (có chỉ báo cuộn); modal trên mobile chuyển thành full-height sheet dễ thao tác bằng ngón cái.

## 2. Đủ 5 Trạng Thái UX Cho Mọi Màn Hình Dữ Liệu

1. **Loading**: Skeleton giữ đúng khung kích thước (chống nhảy bố cục CLS), tránh màn hình trắng trơn.
2. **Success**: Dữ liệu format chuẩn locale/tiền tệ/ngày giờ, cắt chữ dài (`truncate`/`line-clamp`) kèm tooltip/chi tiết.
3. **Empty**: Thông điệp rõ ràng + nút hành động chính (CTA) phù hợp ngữ cảnh.
4. **Error**: Thông báo dễ hiểu + nút **Thử lại (Retry)**, giữ nguyên dữ liệu form người dùng vừa nhập.
5. **Unauthorized / Forbidden / Offline**: Điều hướng hoặc giải thích rõ thay vì spinner quay vô tận.

## 3. Accessibility (WCAG 2.1 AA)

- **HTML ngữ nghĩa trước ARIA**: Dùng `<button>` cho hành động, `<a href>` cho điều hướng, `<label htmlFor>` gắn chặt với `<input>`, cấu trúc heading `<h1>` → `<h2>` → `<h3>` liên tục.
- **Bàn phím & Focus**: Toàn bộ thao tác mở/đóng modal, dropdown, tabs, submit form phải dùng được bằng `Tab`/`Shift+Tab`/`Enter`/`Escape`; giữ `:focus-visible` rõ ràng (cấm `outline: none` mà không thay bằng focus ring rõ); modal bắt buộc có **focus trap** và trả focus về nút mở khi đóng.
- **Tương phản & Ảnh**: Tỉ lệ tương phản chữ thường >= `4.5:1`; mọi ảnh nội dung có `alt` mô tả, icon trang trí gắn `aria-hidden="true"`, nút chỉ có icon gắn `aria-label`.

## 4. Core Web Vitals & Cảm Giác Mượt

- Đặt `width`/`height` hoặc `aspect-ratio` cho ảnh/media để giữ `CLS < 0.1`; ưu tiên tải sớm ảnh hero (LCP), lazy-load ảnh dưới màn hình; tránh render danh sách hàng nghìn dòng không ảo hóa (dùng virtualization khi > ~200 dòng).

## Kiểm Chứng

- Test component bằng Testing Library theo role/label (`getByRole`, `getByLabelText`) để đồng thời khóa accessibility.
- Kiểm tra trên trình duyệt ở 2 viewport tối thiểu (`1280×800` và `390×844`) bằng Playwright (`fe-qa-e2e-verifier`).
