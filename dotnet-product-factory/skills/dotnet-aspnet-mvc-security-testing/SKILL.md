---
name: dotnet-aspnet-mvc-security-testing
description: >-
  Harden and integration-test ASP.NET Core MVC applications — preventing Over-Posting, CSRF,
  XSS, Open Redirects, and IDOR/cross-tenant leaks, and writing WebApplicationFactory + HTML
  parsing tests covering Antiforgery tokens, PRG redirects, and auth boundaries.
license: MIT
---

# ASP.NET Core MVC Security Hardening & Integration Testing

Read [rules/AGENTS.md](../../rules/AGENTS.md), [dotnet-aspnet-mvc](../dotnet-aspnet-mvc/SKILL.md), and [dotnet-multi-tenant-auth](../dotnet-multi-tenant-auth/SKILL.md).

## 1. Non-Negotiable MVC Security Controls

| Threat | Required Control |
| :--- | :--- |
| **Over-Posting / Mass Assignment** | Never bind EF Core entities on `[HttpPost]` actions; use dedicated `InputModel` records/classes containing ONLY editable fields. Never trust hidden inputs for `Price`, `Role`, `UserId`, or `<TenantKey>`. |
| **CSRF** | Register `options.Filters.Add(new AutoValidateAntiforgeryTokenAttribute())` globally in `AddControllersWithViews(...)` so every state-changing POST/PUT/DELETE is protected automatically. |
| **XSS** | Rely on Razor's default `@Model.Prop` HTML encoding; forbid `@Html.Raw(...)` on untrusted/DB content unless passed through a vetted HTML sanitizer (`Ganss.Xss.HtmlSanitizer`). Emit strict CSP headers (prefer per-request nonces over `'unsafe-inline'`). |
| **Open Redirect** | On login/logout/return flows, ALWAYS validate `returnUrl` with `LocalRedirect(returnUrl)` or `Url.IsLocalUrl(returnUrl)` — never `Redirect(returnUrl)` directly! |
| **Access Control / IDOR** | Enforce `[Authorize]` on Controllers/Actions AND verify ownership (`user-scoped`) or `<TenantKey>` (`multi-tenant`) inside Application handlers matching the project's `tenancyMode`. |
| **Cookie Hardening** | Configure `HttpOnly = true`, `SecurePolicy = CookieSecurePolicy.Always` (production), `SameSite = SameSiteMode.Lax` (or `Strict`), and validate `SecurityStamp` periodically. |

## 2. Testing MVC End-to-End with `WebApplicationFactory`

- Disable auto-redirect on test `HttpClient` (`AllowAutoRedirect = false`) so tests can explicitly assert exact status codes:
  - Anonymous hitting protected route → `302` redirect to `/Account/Login` (or `401` on AJAX).
  - Wrong role / wrong owner / cross-tenant → `403` / `404` per contract.
  - Missing or tampered Antiforgery token on POST → `400 Bad Request`.
  - Invalid form submission → `200` (or `422`) returning the form View with preserved input + validation error message.
  - Valid PRG mutation → `302 Redirect` to the target detail/list route + verify persisted DB row!
- **Antiforgery token extraction in tests**: Perform `GET` on the form page, parse `<input name="__RequestVerificationToken" value="..." />` (e.g. via AngleSharp or regex helper) + preserve the antiforgery cookie in `HttpClient`, then send `POST` with `FormUrlEncodedContent` — never disable antiforgery globally in production code just to make tests easier.

## Verification

- Execute `dotnet test` covering all 5 security/PRG assertions above plus unit tests for Controllers/Validators; report `Not run` for Testcontainers SQL if Docker is unavailable.
