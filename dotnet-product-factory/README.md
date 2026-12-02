# .NET Product Factory

Bộ **Plugin + 37 Skills + Rules + 10 Core / 4 On-Demand Full-SDLC AI Agents** tái sử dụng được cho toàn hệ sinh thái **.NET đa Archetype**: **Web API (Modular Monolith)**, **Class Library / NuGet**, **WPF**, **WinForms**, **ASP.NET Core MVC**, **Blazor**, và **Worker Services** — linh hoạt mọi chế độ cô lập (`single-tenant`, `user-scoped`, `multi-tenant`, `service-public`), tương thích Antigravity, Claude Code & Codex CLI.

## Cấu trúc thư mục

- [plugin.json](./plugin.json) — Manifest Antigravity Plugin (`v1.4.0`).
- [hooks.json](./hooks.json) + [intent-auto-orchestrator.ps1](./hooks/intent-auto-orchestrator.ps1) + [post-code-router.ps1](./hooks/post-code-router.ps1) + [model-routing.json](./hooks/model-routing.json) — Hook `PreInvocation` tự nhận diện `projectType` & `tenancyMode` (từ `.agents/project-profile.json` hoặc prompt) + bơm bảng Model chính/phụ (`cross-family` / `gemini-only` / `budget`), và hook `PostToolUse` + `Stop` tự định tuyến agent kiểm định khi sửa `.cs`/`.xaml`/`.cshtml`/`.razor`. Dùng với Claude Code qua [claude-hooks.example.json](./hooks/claude-hooks.example.json).
- [rules/AGENTS.md](./rules/AGENTS.md) — Bộ bất biến kiến trúc cốt lõi cho đa archetype `.NET` (7 `projectType`, 4 `tenancyMode`, external I/O/resilience, observability, bảng định tuyến agent & model).
- `skills/` — 37 kỹ năng kỹ thuật (nạp theo nhu cầu từng loại dự án):
  - **Blazor Suite (5 skills):**
    - [dotnet-blazor](./skills/dotnet-blazor/SKILL.md) *(Render Modes SSR/Server/WASM/Auto, kiến trúc nền)*
    - [dotnet-blazor-forms-validation](./skills/dotnet-blazor-forms-validation/SKILL.md) *(EditForm SSR/Interactive, `SupplyParameterFromForm`, `EditContext`, `InputFile`, Antiforgery)*
    - [dotnet-blazor-data-state](./skills/dotnet-blazor-data-state/SKILL.md) *(`IDbContextFactory`, `[PersistentState]` prerendering, `CascadingValueSource<T>`, `ErrorBoundary`)*
    - [dotnet-blazor-auth-jsinterop](./skills/dotnet-blazor-auth-jsinterop/SKILL.md) *(`AuthorizeRouteView`, Identity static routing, collocated `.razor.js`, `IAsyncDisposable`)*
    - [dotnet-blazor-testing](./skills/dotnet-blazor-testing/SKILL.md) *(bUnit component tests + Playwright cho Blazor Server/WASM & `#blazor-error-ui`)*
  - **Windows Desktop Suite — WPF & WinForms (6 skills):**
    - [dotnet-wpf](./skills/dotnet-wpf/SKILL.md) *(Kiến trúc WPF MVVM, Generic Host, Dispatcher, High-DPI)*
    - [dotnet-wpf-xaml-styling](./skills/dotnet-wpf-xaml-styling/SKILL.md) *(XAML Binding, Converters, `DataTemplate`, `DynamicResource` Light/Dark theme, DataGrid virtualization)*
    - [dotnet-winforms](./skills/dotnet-winforms/SKILL.md) *(WinForms MVP/MVVM-lite, Designer Serialization Contract, GDI Dispose)*
    - [dotnet-winforms-binding-controls](./skills/dotnet-winforms-binding-controls/SKILL.md) *(`BindingList<T>`, `BindingSource`, .NET 8+ `Command`, `DataGridView` perf, CodeDOM serialization, High-DPI)*
    - [dotnet-mvvm-toolkit-di](./skills/dotnet-mvvm-toolkit-di/SKILL.md) *(`CommunityToolkit.Mvvm` 8.x source generators + `Microsoft.Extensions.Hosting` DI)*
    - [dotnet-desktop-packaging-interop](./skills/dotnet-desktop-packaging-interop/SKILL.md) *(`[LibraryImport]`/P/Invoke + `SafeHandle`, Single-file / MSIX / Velopack, DPAPI)*
  - **ASP.NET Core MVC Suite (3 skills):**
    - [dotnet-aspnet-mvc](./skills/dotnet-aspnet-mvc/SKILL.md) *(Controller mỏng, ViewModels, PRG, Antiforgery)*
    - [dotnet-aspnet-mvc-razor-ui](./skills/dotnet-aspnet-mvc-razor-ui/SKILL.md) *(Layouts, ViewComponents, TagHelpers, HTMX progressive enhancement, responsive Razor)*
    - [dotnet-aspnet-mvc-security-testing](./skills/dotnet-aspnet-mvc-security-testing/SKILL.md) *(Chống Over-Posting/CSRF/XSS/Open Redirect + `WebApplicationFactory` HTML & Antiforgery tests)*
  - **Class Library & NuGet Suite (3 skills):**
    - [dotnet-class-library](./skills/dotnet-class-library/SKILL.md) *(Public API tối giản, SemVer, `ConfigureAwait(false)`, Multi-targeting, Trimming/AOT)*
    - [dotnet-nuget-publishing](./skills/dotnet-nuget-publishing/SKILL.md) *(Local `.nupkg` verification, SourceLink, `.snupkg` & keyless GitHub Actions OIDC Trusted Publishing)*
    - [dotnet-roslyn-source-generators](./skills/dotnet-roslyn-source-generators/SKILL.md) *(`IIncrementalGenerator` caching, value-equatable models, diagnostics & `CSharpGeneratorDriver` tests)*
  - **Backend / Modular Monolith / Data / Messaging (12 skills):**
    - [dotnet-modular-monolith-bootstrap](./skills/dotnet-modular-monolith-bootstrap/SKILL.md) (kèm [building-blocks-blueprint.md](./skills/dotnet-modular-monolith-bootstrap/references/building-blocks-blueprint.md))
    - [dotnet-module-scaffold](./skills/dotnet-module-scaffold/SKILL.md) (kèm [new-module.ps1](./skills/dotnet-module-scaffold/scripts/new-module.ps1))
    - [dotnet-cqrs-vertical-slice](./skills/dotnet-cqrs-vertical-slice/SKILL.md) (kèm [vertical-slice-example.md](./skills/dotnet-cqrs-vertical-slice/examples/vertical-slice-example.md))
    - [dotnet-minimal-api-contracts](./skills/dotnet-minimal-api-contracts/SKILL.md)
    - [dotnet-efcore-module-persistence](./skills/dotnet-efcore-module-persistence/SKILL.md)
    - [dotnet-multi-tenant-auth](./skills/dotnet-multi-tenant-auth/SKILL.md) *(Auth, RBAC, IDOR & Multi-Tenant linh hoạt theo `tenancyMode`)*
    - [dotnet-outbox-messaging-workers](./skills/dotnet-outbox-messaging-workers/SKILL.md)
    - [dotnet-observability-resilience](./skills/dotnet-observability-resilience/SKILL.md)
    - [dotnet-performance-caching](./skills/dotnet-performance-caching/SKILL.md)
    - [dotnet-legacy-migration](./skills/dotnet-legacy-migration/SKILL.md)
    - [dotnet-modular-verification](./skills/dotnet-modular-verification/SKILL.md)
    - [sdlc-orchestrator](./skills/sdlc-orchestrator/SKILL.md)
  - **Chuyên sâu C# / Runtime / Tooling / AI *(tổng hợp từ `dotnet/skills` & `Aaronontheweb/dotnet-skills`, MIT — 8 skills)*:**
    - [dotnet-csharp-concurrency](./skills/dotnet-csharp-concurrency/SKILL.md) *(Escalation ladder: async/await → Channels → PeriodicTimer → SemaphoreSlim)*
    - [dotnet-aot-serialization](./skills/dotnet-aot-serialization/SKILL.md) *(Native AOT, IL trimming, `JsonSerializerContext`, `[DynamicallyAccessedMembers]`)*
    - [dotnet-test-quality-antipatterns](./skills/dotnet-test-quality-antipatterns/SKILL.md) *(Test anti-patterns, weak oracles, anti-slop rejection, Verify snapshots)*
    - [dotnet-benchmarking-diagnostics](./skills/dotnet-benchmarking-diagnostics/SKILL.md) *(BenchmarkDotNet, `dotnet-trace`, `dotnet-counters`, `dotnet-dump`)*
    - [dotnet-msbuild-cpm](./skills/dotnet-msbuild-cpm/SKILL.md) *(MSBuild anti-patterns, Central Package Management, `.binlog` analysis)*
    - [dotnet-aspire-testing-containers](./skills/dotnet-aspire-testing-containers/SKILL.md) *(Aspire `DistributedApplicationTestingBuilder` + zero-Dockerfile `PublishContainer`)*
    - [dotnet-ai-ml-integration](./skills/dotnet-ai-ml-integration/SKILL.md) *(ML.NET vs `Microsoft.Extensions.AI` vs Agent Framework vs VectorData RAG vs ONNX/Ollama)*
    - [dotnet-version-upgrade](./skills/dotnet-version-upgrade/SKILL.md) *(Nâng cấp .NET 8→9→10/11, breaking changes, incremental Nullable, xUnit v3/MTP)*
- `agents/` — 10 core agents + 4 on-demand specialists:
  - Pha 1 (Spec & Kiến trúc): [product-analyst](./agents/product-analyst.md), [solution-architect](./agents/solution-architect.md)
  - Pha 2 (Thi công): [backend-engineer](./agents/backend-engineer.md), [migration-engineer](./agents/migration-engineer.md), [frontend-engineer](./agents/frontend-engineer.md), cùng 2 chuyên gia *On-demand*: [dotnet-desktop-engineer](./agents/dotnet-desktop-engineer.md) *(WPF/WinForms)* & [dotnet-web-ui-engineer](./agents/dotnet-web-ui-engineer.md) *(MVC/Blazor)*
  - Pha 3 (Kiểm định độc lập — Read-only): [security-code-reviewer](./agents/security-code-reviewer.md), [contract-guardian](./agents/contract-guardian.md), [qa-verifier](./agents/qa-verifier.md), [root-cause-investigator](./agents/root-cause-investigator.md), cùng 2 chuyên gia *On-demand*: [e2e-browser-tester](./agents/e2e-browser-tester.md) & [performance-reliability-engineer](./agents/performance-reliability-engineer.md)
  - Pha 4 (Đóng gói & Phát hành): [devops-release-engineer](./agents/devops-release-engineer.md)

## Cài đặt & Sử dụng

### 1. Dùng làm Plugin toàn máy cho Antigravity
Sao chép (hoặc symlink) thư mục `dotnet-product-factory/` vào `~/.gemini/config/plugins/dotnet-product-factory`, hoặc khai báo đường dẫn trong `plugins.json`.

### 2. Dùng trong 1 dự án cụ thể (Antigravity + Claude Code)
- **Antigravity**: Đặt dưới `.agents/plugins/dotnet-product-factory/` (hoặc copy nội dung `rules/`, `skills/` vào `.agents/`).
- **Claude Code**: Copy `agents/*.md` vào `.claude/agents/` (hoặc `~/.claude/agents/`), và dẫn chiếu `skills/` vào `.claude/skills/`.

### 3. Bắt đầu từ ý tưởng → sản phẩm
1. Khởi tạo repo mới với [dotnet-modular-monolith-bootstrap](./skills/dotnet-modular-monolith-bootstrap/SKILL.md).
2. Kích hoạt [sdlc-orchestrator](./skills/sdlc-orchestrator/SKILL.md) để chạy tuần tự 4 pha cùng 3 cổng duyệt của bạn (PRD → Tech Design & Contract → Merge/Release).
3. Mỗi module nghiệp vụ mới sinh tự động bằng [new-module.ps1](./skills/dotnet-module-scaffold/scripts/new-module.ps1).
