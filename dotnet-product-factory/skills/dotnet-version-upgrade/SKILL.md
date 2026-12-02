---
name: dotnet-version-upgrade
description: >-
  Safely upgrade .NET SDKs and target frameworks (.NET 8 to 9, 9 to 10/11), audit breaking changes,
  adopt nullable reference types incrementally, and migrate test suites (xUnit v3, MSTest v3/v4,
  Microsoft.Testing.Platform) without Big-Bang regressions.
license: MIT
---

# .NET SDK, Framework, Nullability & Test Stack Upgrades

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-upgrade/*`, `dotnet-breaking-changes`, `dotnet-test-migration/*`, MIT).

## 1. Incremental Upgrade Discipline

- **Upgrade one major TFM or concern at a time**: Separate SDK/TFM bumps (`net8.0` → `net9.0` → `net10.0`), NuGet package upgrades, and Nullable/Test-framework migrations into distinct verifiable steps — never mix them with feature work.
- **Pin SDK first**: Update `global.json` and confirm `dotnet --version` matches locally before changing `<TargetFramework>` in `Directory.Build.props` or `.csproj`.
- **Update Central Packages cleanly**: Bump `Microsoft.*`, `AspNetCore.*`, `EntityFrameworkCore.*` together in `Directory.Packages.props` to matching major versions to prevent diamond-dependency downgrade warnings (`NU1605`).

## 2. Auditing Breaking Changes

- Check official breaking-change areas after bumping TFM:
  - ASP.NET Core / Minimal API / OpenAPI (`Microsoft.AspNetCore.OpenApi` vs Swashbuckle) and `System.Text.Json` defaults.
  - EF Core query translation & migration snapshot changes (always run `dotnet ef migrations has-pending-model-changes` after upgrading EF Core!).
  - Container base images / non-root default ports (`8080` in .NET 8+).
  - Public library contracts (`PublicAPI.*.txt` / `EnablePackageValidation=true` / `InternalsVisibleTo`).
- Fix new compiler/analyzer warnings directly — never blanket-silence them with `<NoWarn>`.

## 3. Incremental Nullable Reference Types (`<Nullable>enable</Nullable>`)

- Roll out project-by-project starting from leaf layers (`.Domain` / `.Contracts` → `.Application` → `.Infrastructure` → `.Presentation`).
- Prefer true nullability contracts (`T?`, `ArgumentNullException.ThrowIfNull`, `[NotNullWhen(true)]`, `required` properties) over spraying null-forgiving `!` operators.

## 4. Test Stack Modernization

- **Microsoft.Testing.Platform (MTP)** / **xUnit v3**: Update runner packages cleanly (`xunit.v3` or `MSTest` v3/v4), verify `dotnet test` discovery and filter syntax (`--filter` vs MTP `--filter-uid`/`--filter-class`), and confirm CI test-result exporters (`trx`/JUnit) still produce reports.

## Verification

- Run `dotnet restore`, `dotnet build -c Release`, full `UnitTests` + `ArchitectureTests` (and `IntegrationTests` when Docker is available), and confirm zero unexpected package downgrades or pending EF model diffs.
