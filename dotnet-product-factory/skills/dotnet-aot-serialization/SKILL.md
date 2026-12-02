---
name: dotnet-aot-serialization
description: >-
  Make .NET 8+ applications and libraries compatible with Native AOT, IL trimming, and source-generated
  System.Text.Json serialization by resolving IL2xxx/IL3xxx warnings cleanly without unsafe suppressions.
license: MIT
---

# Native AOT, IL Trimming & Source-Generated Serialization

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-aot-compat`, MIT) and [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) (`aot-trimming`, `serialization`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md). Let compiler warnings drive every edit: **build → pick warning → fix innermost site → rebuild**.

## 1. Critical Rules (Never Suppress Unsafe Warnings)

- **NEVER** use `#pragma warning disable IL2026` (or any `IL2xxx`/`IL3xxx`) — the Roslyn analyzer goes silent while the IL trimmer and AOT compiler still fail or break at runtime.
- **NEVER** slap `[UnconditionalSuppressMessage]` to silence real reflection — preserve static analysis flow or propagate `[RequiresUnreferencedCode]` / `[RequiresDynamicCode]` honestly to callers.

## 2. Enable Analyzers Safely (Including Multi-Targeted Projects)

```xml
<PropertyGroup>
  <IsAotCompatible Condition="$([MSBuild]::IsTargetFrameworkCompatible('$(TargetFramework)', 'net8.0'))">true</IsAotCompatible>
</PropertyGroup>
```

Collect warnings cleanly:
```powershell
dotnet build <project.csproj> -f net10.0 --no-incremental
```

## 3. Triage & Fix Recipes by Warning Code

| Warning | Root Cause | Fix Strategy |
| :--- | :--- | :--- |
| `IL2026` / `IL3050` on `JsonSerializer` | Reflection-based JSON serialization | **Create a `JsonSerializerContext` source generator** and pass `MyJsonContext.Default.<Type>` at call sites |
| `IL2070` / `IL2067` / `IL2075` | Reflection on unannotated `Type` | Annotate parameter/return with `[DynamicallyAccessedMembers(DynamicallyAccessedMemberTypes.PublicProperties)]` and cascade outward |
| `IL2072` | `Type` boxed into `object` / `object[]` loses annotation | Refactor to pass strongly-typed `Type` directly with `[DynamicallyAccessedMembers]` |
| `IL2091` | Generic constraint missing matching annotation | Ensure caller's `DynamicallyAccessedMemberTypes` is a superset of callee's |
| `IL3000` | `Assembly.Location` empty in single-file / AOT | Replace with `AppContext.BaseDirectory` |

## 4. Source-Generated `System.Text.Json` Pattern

```csharp
[JsonSourceGenerationOptions(
    PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase,
    DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull)]
[JsonSerializable(typeof(OrderDtoV1))]
[JsonSerializable(typeof(List<OrderDtoV1>))]
internal sealed partial class OrdersJsonContext : JsonSerializerContext { }
```

- For Minimal APIs, chain `options.SerializerOptions.TypeInfoResolverChain.Insert(0, OrdersJsonContext.Default);`.
- For polymorphic hierarchies, annotate base types with `[JsonPolymorphic]` and explicit `[JsonDerivedType(typeof(...), "discriminator")]`.

## Verification

- `dotnet build` with zero `IL2xxx`/`IL3xxx` warnings on all `net8.0+` target frameworks.
- `dotnet publish -c Release` (and `dotnet pack` for libraries) succeeds cleanly without trim/AOT errors; unit tests verify JSON round-trips (camelCase, nulls, enums, polymorphism).
