---
name: dotnet-nuget-publishing
description: >-
  Package and securely publish .NET Class Libraries, dotnet tools, MCP servers, and templates to
  NuGet.org using local .nupkg verification, SourceLink, symbol packages (.snupkg), and keyless
  GitHub Actions OIDC Trusted Publishing (NuGet/login@v1).
license: MIT
---

# NuGet Packaging & Keyless OIDC Trusted Publishing

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-advanced/nuget-trusted-publishing`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [dotnet-class-library](../dotnet-class-library/SKILL.md).

## 1. Classify Packable Projects & Validate Metadata

Check both `.csproj` and `Directory.Build.props` before packing:

| Package Type | Detection Marker | Mandatory Metadata |
| :--- | :--- | :--- |
| **Class Library** | Default library (`IsPackable != false`) | `PackageId`, `Version` (SemVer), `Authors`, `Description`, `PackageLicenseExpression`, `PackageReadmeFile`, `RepositoryUrl` |
| **Dotnet Tool** | `<PackAsTool>true</PackAsTool>` | Above + `ToolCommandName` |
| **MCP Server** | `<PackageType>McpServer</PackageType>` | Above + `.mcp/server.json` packaged with matching version |
| **Template Pack** | `<PackageType>Template</PackageType>` | Above + `.template.config/template.json` |

- **Irreversible warning**: NuGet `PackageId` and published version numbers are permanent on nuget.org — never change `PackageId` or delete tags/releases without explicit user confirmation.
- Enable deterministic, debuggable builds:
  ```xml
  <PropertyGroup>
    <Deterministic>true</Deterministic>
    <ContinuousIntegrationBuild Condition="'$(GITHUB_ACTIONS)' == 'true'">true</ContinuousIntegrationBuild>
    <IncludeSymbols>true</IncludeSymbols>
    <SymbolPackageFormat>snupkg</SymbolPackageFormat>
    <EmbedUntrackedSources>true</EmbedUntrackedSources>
    <EnablePackageValidation>true</EnablePackageValidation>
  </PropertyGroup>
  ```

## 2. Mandatory Local Pack Verification (Before First Publish)

```powershell
dotnet test -c Release
dotnet pack -c Release -o ./artifacts
```

- Inspect the produced `.nupkg` (it is a `.zip` archive) to confirm exact target framework folders (`lib/net8.0/`, `lib/net10.0/`), XML docs, `README.md`, license metadata, and **zero** stray files or secrets.
- For dotnet tools, test installing/running/uninstalling from `./artifacts` locally before pushing.

## 3. Keyless GitHub Actions OIDC Trusted Publishing (Replaces `NUGET_API_KEY`)

Prefer OIDC Trusted Publishing over long-lived NuGet API keys (zero secrets to leak or rotate; nuget.org only):

```yaml
permissions:
  contents: read
  id-token: write

jobs:
  publish:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-dotnet@v4
      - run: dotnet test -c Release
      - run: dotnet pack -c Release -o ./artifacts
      - uses: NuGet/login@v1
        id: login
        with:
          user: ${{ vars.NUGET_USER }}
      - run: dotnet nuget push ./artifacts/*.nupkg --api-key ${{ steps.login.outputs.NUGET_API_KEY }} --source https://api.nuget.org/v3/index.json --skip-duplicate
```

- On `nuget.org/account/trustedpublishing`, configure the policy with **exact repo owner, repo name, and workflow filename** (e.g., `publish.yml` — filename only, NOT the YAML `name:` field!).

## Verification

- Verify `dotnet test -c Release` and `dotnet pack -c Release -o ./artifacts` pass with zero `NU5xxx` / `CP0xxx` package-validation warnings, and validate GitHub Actions YAML syntax before release.
