---
name: fe-seo-i18n-bundling
description: >-
  Configure technical SEO (metadata, OpenGraph, JSON-LD, sitemap/robots), internationalization
  and Intl formatting, modern Vite/Next.js/Angular bundle optimization, asset/font loading,
  and HTTP security/CSP headers.
license: MIT
---

# Technical SEO, i18n, Asset Optimization & Bundling

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [fe-responsive-a11y-ui](../fe-responsive-a11y-ui/SKILL.md).

## 1. Technical SEO (Public / Marketing / SSR Pages)

- **Metadata & OpenGraph**: Emit unique `<title>`, `<meta name="description">`, canonical URL (`alternates.canonical`), `og:title`/`og:description`/`og:image`, and `twitter:card` per public route (`generateMetadata` in Next.js, Angular `Title` + `Meta` services).
- **Crawlability**: Ship valid `/robots.txt` and dynamic `/sitemap.xml` excluding authenticated/admin/preview routes (`noindex` on private or filter-explosion pages).
- **Structured Data (JSON-LD)**: Render sanitized `application/ld+json` for articles, products, FAQs, and breadcrumbs (escape `</script>` sequences safely!).

## 2. Internationalization (`i18n`) & Locale Formatting

- Externalize user-facing strings when multi-language support is required (`next-intl`, `react-i18next`, Angular `@angular/localize`); avoid string concatenation that breaks word order across languages (use ICU plural/parameter messages).
- Format all currency, numbers, percentages, and dates using native **`Intl.NumberFormat` / `Intl.DateTimeFormat`** with explicit locale + timezone (never hardcode `MM/DD/YYYY` or `$` concatenation).
- Keep `<html lang="...">` accurate and avoid hardcoding fixed pixel widths on buttons/nav labels so longer translations do not clip.

## 3. Build, Assets & Security Headers

- **Bundle hygiene**: Audit production chunk sizes (`vite-bundle-visualizer`, `@next/bundle-analyzer`, Angular `budgets` in `angular.json`); eliminate unused locales/heavy libraries (`moment` → `date-fns`/`Intl`, `lodash` → native ES / targeted imports).
- **Images & Fonts**: Serve responsive WebP/AVIF with explicit dimensions/aspect-ratio (prevent CLS), preload only the primary LCP hero image, and self-host/subset fonts (`next/font` or `font-display: swap`).
- **Cache & Security Headers**: Immutable long-term cache (`Cache-Control: public, max-age=31536000, immutable`) for content-hashed static assets, `no-cache` for HTML entrypoints, and strict `Content-Security-Policy`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`.

## Verification

- Run production build (`vite build` / `next build` / `ng build`), verify bundle size budgets, check rendered `<head>` metadata & `<html lang>` on SSR/built HTML, and confirm zero broken assets or CSP violations in browser console.
