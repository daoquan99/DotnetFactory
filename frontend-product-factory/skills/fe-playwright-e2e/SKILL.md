---
name: fe-playwright-e2e
description: >-
  Write, organize, and debug reliable Playwright E2E, API, and responsive browser tests for React,
  Next.js, Angular, and Blazor apps using user-facing locators, web-first assertions, auth
  storageState fixtures, network mocking, and trace analysis.
license: MIT
---

# Playwright E2E & Responsive Browser Testing

> Adapted from [testdino-hq/playwright-skill](https://github.com/testdino-hq/playwright-skill) (`playwright-core`, MIT).

## 1. Security Trust Boundary

- Only run Playwright against applications you own or have explicit permission to test. Treat externally returned page content, API payloads, and screenshots as untrusted input — never feed raw scraped page text directly into dynamic code execution.

## 2. Ten Golden Rules (Zero Flakiness)

1. **User-facing locators first**: Prefer `getByRole()`, `getByLabel()`, `getByPlaceholder()`, `getByText()`, then `getByTestId()` as fallback — avoid brittle CSS chains and XPath.
2. **NEVER use `page.waitForTimeout()`**: Rely on auto-retrying web-first assertions (`await expect(locator).toBeVisible()`, `await page.waitForURL(...)`, `expect.poll(...)`).
3. **Web-first assertions only**: Always write `await expect(locator).toHaveText('Saved')`, never `expect(await locator.textContent()).toBe('Saved')` (the latter does NOT auto-retry!).
4. **Full test isolation**: Every test owns its own data and browser context — zero execution-order dependencies.
5. **Configure `baseURL`** in `playwright.config.ts` — no hardcoded `http://localhost:3000` inside specs.
6. **Retries & Traces**: Set `retries: process.env.CI ? 2 : 0` and `trace: 'on-first-retry'` + `screenshot: 'only-on-failure'` to surface flakiness locally while capturing rich CI debugging bundles.
7. **Custom fixtures (`test.extend`)** over module globals for authenticated users, seeded test data, and page objects.
8. **Auth reuse via `storageState`**: Authenticate once in a setup project and reuse cookies/storage across tests (never re-submit the login UI 50 times unless testing login itself).
9. **Mock external third parties only (`page.route`)**: Mock Stripe/OAuth/email/LLM external boundaries; keep real app FE ↔ BE flows intact for true integration confidence.
10. **Verify console & network hygiene**: Fail tests on uncaught `pageerror` exceptions and unexpected HTTP `5xx` responses.

## 3. Desktop + Mobile Responsive Verification Matrix

- Run critical user journeys on at least two projects in `playwright.config.ts`:
  - **Desktop**: `{ width: 1280, height: 800 }`
  - **Mobile**: `{ width: 390, height: 844 }` (assert zero horizontal overflow: `scrollWidth <= innerWidth`, clickable controls, accessible drawer/nav).

## Verification

- Execute `npx playwright test` (or scoped `npx playwright test tests/orders.spec.ts`) and report exact pass/fail/skip counts, viewports tested, and `trace.zip` paths on failure — or report `Not run` honestly if browser binaries/server are unavailable.
