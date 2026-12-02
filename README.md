# Product Factory Kit — .NET & Frontend AI Agent Plugins

Reusable AI Agent plugin suites (**40 Curated Skills + Rules + Hooks + 23 Full-SDLC Agents**) compatible with **Google Antigravity (`agy`)**, **Claude Code**, and **Codex CLI**. Run each plugin standalone or side-by-side for full-stack **.NET** and **Modern Frontend** delivery.

## Plugins Included

| Plugin | Version | Supported Scope | Components | Documentation |
| :--- | :---: | :--- | :--- | :--- |
| **`dotnet-product-factory`** | `v1.3.0` | **7 .NET archetypes**: Web API (Modular Monolith), Class Library / NuGet, WPF, WinForms, ASP.NET Core MVC, Blazor, Worker Service | `25 skills` • `14 agents` (10 core + 4 on-demand) • `1 rule` • `1 hook` | [dotnet-product-factory/README.md](./dotnet-product-factory/README.md) |
| **`frontend-product-factory`** | `v1.1.0` | **3 Frontend stacks**: React + Vite, Next.js (App Router), Modern Angular (Standalone + Signals) | `15 skills` • `9 agents` (7 core + 2 on-demand) • `1 rule` • `1 hook` | [frontend-product-factory/README.md](./frontend-product-factory/README.md) |

## Key Capabilities

- **Flexible Data Isolation (`tenancyMode`)**: Supports `single-tenant`, `user-scoped`, `multi-tenant` (custom domain `<TenantKey>` such as `TenantId`, `WorkspaceId`, `OrganizationId`), and `service-public` — never invents unnecessary tenant tables or workspace routes.
- **Right-Sized Architecture by `projectType` / `framework`**: Automatically detects project profiles from `.agents/project-profile.json`, `.agents/fe-profile.json`, framework config files (`angular.json`, `next.config.*`, `vite.config.*`), or prompt intent — never forces 8-project Web API Modular Monolith onto Class Libraries or Desktop apps.
- **Deep Curated Skill Library (40 Skills)**:
  - **.NET (25 skills)**: Web API Modular Monolith, Class Library/NuGet, WPF, WinForms (Designer-safe), ASP.NET Core MVC, Blazor, EF Core & Performance, Outbox/Inbox Workers, Observability/Resilience, Legacy Migration, Concurrency Patterns, Native AOT & Serialization, Test Anti-Patterns & Anti-Slop, BenchmarkDotNet & Diagnostics, MSBuild/CPM & Binlog, Aspire Testing & SDK Containers, .NET AI/ML (`Microsoft.Extensions.AI` & ML.NET), and SDK/Framework Upgrades.
  - **Frontend (15 skills)**: React + Vite, Next.js App Router, Modern Angular (Signals/Resource/Aria), Visual Design Craft, React Performance & Composition Patterns, Tailwind CSS v4 & shadcn/ui, Playwright E2E, Strict TypeScript Patterns, Enterprise Forms/Tables/CRUD, API Contract & State, Responsive & WCAG 2.1 AA Accessibility, SEO/i18n/Bundling, and 6-Level Verification.
- **Unified Primary & Fallback Model Routing (`agy`)**: Centralized in [dotnet-product-factory/hooks/model-routing.json](./dotnet-product-factory/hooks/model-routing.json) and [frontend-product-factory/hooks/model-routing.json](./frontend-product-factory/hooks/model-routing.json) with 3 profiles (`cross-family` default pairing Gemini 4 + Claude 5.5, `gemini-only`, and `budget`) plus `save-credits` automatic quota fallback.
- **Adversarial Debate & Post-Code Auto-Routing**: Independent read-only Security, Contract, and QA/E2E verification agents routed automatically on code changes with zero namespace or hook collision between the two plugins.

## Quick Install (Antigravity `agy`)

```powershell
# Copy both plugins into your global Antigravity plugins directory
Copy-Item -Path .\dotnet-product-factory   -Destination "$env:USERPROFILE\.gemini\config\plugins\dotnet-product-factory"   -Recurse -Force
Copy-Item -Path .\frontend-product-factory -Destination "$env:USERPROFILE\.gemini\config\plugins\frontend-product-factory" -Recurse -Force

# Verify discovery & enable
agy plugin list
agy plugin enable dotnet-product-factory
agy plugin enable frontend-product-factory
```

## Automated Verification Suite

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-hooks.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-frontend-factory.ps1
```

## Prompt Override Tags

- **Archetype / Framework**: `[web-api]` • `[class-library]` • `[wpf]` • `[winforms]` • `[mvc]` • `[blazor]` • `[react-vite]` • `[nextjs]` • `[angular]`
- **Isolation Scope**: `[single-tenant]` • `[user-scoped]` • `[multi-tenant:OrganizationId]` • `[service-public]`
- **Model & Quota Policy**: `[cross-family]` • `[gemini-only]` • `[budget]` • `[use-fallback]` • `[save-credits]` • `[allow-ai-credits]`
- **Execution Gates**: `[hands-off]` • `[approve-plan]` • `[manual-gates]` • `[debate-off]`

## Open-Source Attributions

Selected specialist skills in this repository are distilled and adapted from official open-source agent skill repositories under their respective permissive licenses:

| Upstream Repository | License | Areas Adapted |
| :--- | :---: | :--- |
| [dotnet/skills](https://github.com/dotnet/skills) *(Microsoft .NET Team)* | MIT | WinForms Designer contract, EF Core query optimization, Native AOT compat, BenchmarkDotNet & diagnostics, test anti-patterns, MSBuild anti-patterns, .NET AI selection, version upgrades |
| [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) | MIT | C# concurrency escalation ladder, Aspire integration testing, SDK container publishing, anti-slop discipline |
| [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) | MIT | React/Next.js performance waterfall & bundle rules, component composition patterns |
| [angular/skills](https://github.com/angular/skills) *(Google Angular Team)* | MIT | Modern Angular Signals (`linkedSignal`, `resource`, `httpResource`), `@defer`, Signal Forms, Angular Aria, testing harnesses |
| [shadcn-ui/ui](https://github.com/shadcn-ui/ui) | MIT | Semantic Tailwind v4 token discipline, shadcn/ui accessible composition & form field rules |
| [testdino-hq/playwright-skill](https://github.com/testdino-hq/playwright-skill) | MIT | Playwright locator strategy, web-first assertions, `storageState`, anti-flakiness golden rules |
| [anthropics/skills](https://github.com/anthropics/skills) | Apache-2.0 | Intentional visual design craft, typography hierarchy, anti-generic-template self-critique, active-voice UX copy |
