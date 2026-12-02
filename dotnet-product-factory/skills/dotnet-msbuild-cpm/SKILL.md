---
name: dotnet-msbuild-cpm
description: >-
  Audit, organize, and troubleshoot .NET MSBuild files (csproj, Directory.Build.props/targets,
  Directory.Packages.props Central Package Management) and binary logs (.binlog) while avoiding
  common MSBuild anti-patterns that break incremental builds or cross-platform portability.
license: MIT
---

# MSBuild Hygiene, Central Package Management & Binlog Diagnostics

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`msbuild-antipatterns`, `binlog-failure-analysis`, `directory-build-organization`, `convert-to-cpm`, MIT).

## 1. MSBuild Anti-Pattern Checklist

| Anti-Pattern | Why It Hurts | Clean Replacement |
| :--- | :--- | :--- |
| `<Exec Command="mkdir/copy/del ..." />` | Non-portable across OS, opaque to incremental builds | Built-in tasks: `<MakeDir>`, `<Copy>`, `<Delete>`, `<Move>`, `<WriteLinesToFile>` |
| Unquoted `Condition="$(Configuration) == Release"` | Breaks when empty or containing spaces | Single-quote both sides: `Condition="'$(Configuration)' == 'Release'"` |
| Hardcoded absolute paths (`C:\...`, `/usr/...`) | Fails on CI and other developer machines | `$(MSBuildThisFileDirectory)`, `$(MSBuildProjectDirectory)`, `$([MSBuild]::GetDirectoryNameOfFileAbove(...))` |
| Restating SDK defaults (`<EnableDefaultItems>true</EnableDefaultItems>`, `<OutputType>Library</OutputType>`) | Adds noise and pins stale behavior on SDK upgrades | Keep `.csproj` minimal — declare only intentional overrides |
| Manual `<Compile Include="Foo.cs" />` in SDK-style projects | Merge conflicts and missed files | Rely on SDK default globs; only use `<Compile Remove="..." />` for opt-outs |
| Custom targets without `Inputs`/`Outputs` | Defeats incremental builds (rebuilds everything every time) | Always declare `Inputs` and `Outputs` on file-generating targets |
| Shared `OutputPath` / `BaseIntermediateOutputPath` across projects | Parallel build race conditions (`bin`/`obj` clash) | Keep unique per-project `bin`/`obj` (or use `UseArtifactsOutput=true`) |

## 2. Central Package Management (`Directory.Packages.props`)

- Enable in root `Directory.Packages.props`:
  ```xml
  <Project>
    <PropertyGroup>
      <ManagePackageVersionsCentrally>true</ManagePackageVersionsCentrally>
      <CentralPackageTransitivePinningEnabled>true</CentralPackageTransitivePinningEnabled>
    </PropertyGroup>
    <ItemGroup>
      <PackageVersion Include="..." Version="..." />
    </ItemGroup>
  </Project>
  ```
- Individual `.csproj` files use `<PackageReference Include="..." />` **without `Version="..."`** (avoid `VersionOverride` except for documented temporary exceptions).
- Keep `Directory.Build.props` for compile-wide defaults (`TargetFramework`, `Nullable`, `ImplicitUsings`, `Deterministic`, `AnalysisLevel=latest-recommended`) and import parent `Directory.Build.props` if nested (`$([MSBuild]::GetPathOfFileAbove('Directory.Build.props', '$(MSBuildThisFileDirectory)../'))`).

## 3. Diagnosing Build Failures with `.binlog`

- Never guess why a restore/build/copy failed — capture a binary log:
  ```powershell
  dotnet build <SolutionOrProject> -bl:msbuild.binlog
  ```
- Inspect evaluated property values, target execution order, `CopyToOutputDirectory` conflicts, and redundant restores directly from `msbuild.binlog` (delete temporary `.binlog` files before committing — they contain local environment info!).

## Verification

- `dotnet restore` + `dotnet build --no-restore` succeeds cleanly with zero `NU1xxx`/`MSBxxx` warnings, and a second consecutive build reports all projects up-to-date (incremental build intact).
