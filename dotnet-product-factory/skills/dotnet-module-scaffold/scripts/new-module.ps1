[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [string]$ModuleName,

    [string]$SchemaName,

    [string]$OutputRoot = '.',

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($ProjectName -notmatch '^[A-Za-z][A-Za-z0-9_.]*$' -or $ProjectName.Contains('..') -or $ProjectName.EndsWith('.')) {
    throw "ProjectName '$ProjectName' is invalid. Use PascalCase/namespace characters without trailing or consecutive dots."
}

if ($ModuleName -notmatch '^[A-Z][A-Za-z0-9]*$') {
    throw "ModuleName '$ModuleName' must be PascalCase alphanumeric starting with an uppercase letter (e.g. Billing, Orders)."
}

if ([string]::IsNullOrWhiteSpace($SchemaName)) {
    $SchemaName = $ModuleName.ToLowerInvariant()
}

if ($SchemaName -notmatch '^[a-z][a-z0-9_]*$') {
    throw "SchemaName '$SchemaName' must match ^[a-z][a-z0-9_]*$."
}

$moduleRoot = Join-Path $OutputRoot (Join-Path 'src/Modules' $ModuleName)
if ((Test-Path $moduleRoot) -and ((Get-ChildItem -Force -Path $moduleRoot | Measure-Object).Count -gt 0)) {
    throw "Target directory '$moduleRoot' already exists and is not empty. Aborting to prevent overwrite."
}

$prefix = "$ProjectName.Modules.$ModuleName"

function Expand-Template {
    param([string]$Template)
    return $Template.Replace('__PROJECT__', $ProjectName).Replace('__MODULE__', $ModuleName).Replace('__SCHEMA__', $SchemaName).Replace('__PREFIX__', $prefix)
}

$files = [ordered]@{}

$files["$prefix.Domain/$prefix.Domain.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.Domain</RootNamespace>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../../../BuildingBlocks/__PROJECT__.BuildingBlocks.Domain/__PROJECT__.BuildingBlocks.Domain.csproj" />
  </ItemGroup>
</Project>
'@

$files["$prefix.Domain/ModuleAssemblyMarker.cs"] = Expand-Template @'
namespace __PREFIX__.Domain;

public static class __MODULE__DomainAssemblyMarker { }
'@

$files["$prefix.Contracts/$prefix.Contracts.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.Contracts</RootNamespace>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../../../BuildingBlocks/__PROJECT__.BuildingBlocks.Contracts/__PROJECT__.BuildingBlocks.Contracts.csproj" />
  </ItemGroup>
</Project>
'@

$files["$prefix.Application/$prefix.Application.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.Application</RootNamespace>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Domain/__PREFIX__.Domain.csproj" />
    <ProjectReference Include="../__PREFIX__.Contracts/__PREFIX__.Contracts.csproj" />
    <ProjectReference Include="../../../BuildingBlocks/__PROJECT__.BuildingBlocks.Application/__PROJECT__.BuildingBlocks.Application.csproj" />
  </ItemGroup>
</Project>
'@

$files["$prefix.Application/Abstractions/Persistence/I${ModuleName}UnitOfWork.cs"] = Expand-Template @'
using __PROJECT__.BuildingBlocks.Application.Abstractions.Transactions;

namespace __PREFIX__.Application.Abstractions.Persistence;

public interface I__MODULE__UnitOfWork : IUnitOfWork { }
'@

$files["$prefix.Application/DependencyInjection.cs"] = Expand-Template @'
using FluentValidation;
using Microsoft.Extensions.DependencyInjection;

namespace __PREFIX__.Application;

public static class DependencyInjection
{
    public static IServiceCollection Add__MODULE__Application(this IServiceCollection services)
    {
        var assembly = typeof(DependencyInjection).Assembly;
        services.AddMediatR(cfg => cfg.RegisterServicesFromAssembly(assembly));
        services.AddValidatorsFromAssembly(assembly);
        return services;
    }
}
'@

$files["$prefix.Infrastructure/$prefix.Infrastructure.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.Infrastructure</RootNamespace>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Application/__PREFIX__.Application.csproj" />
    <ProjectReference Include="../__PREFIX__.Domain/__PREFIX__.Domain.csproj" />
    <ProjectReference Include="../__PREFIX__.Contracts/__PREFIX__.Contracts.csproj" />
    <ProjectReference Include="../../../BuildingBlocks/__PROJECT__.BuildingBlocks.Infrastructure/__PROJECT__.BuildingBlocks.Infrastructure.csproj" />
  </ItemGroup>
</Project>
'@

$files["$prefix.Infrastructure/Persistence/${ModuleName}DbContext.cs"] = Expand-Template @'
using __PROJECT__.BuildingBlocks.Application.Abstractions.Clock;
using __PROJECT__.BuildingBlocks.Application.Abstractions.DomainEvents;
using __PROJECT__.BuildingBlocks.Application.Abstractions.Identity;
using __PROJECT__.BuildingBlocks.Infrastructure.Persistence;
using __PREFIX__.Application.Abstractions.Persistence;
using MediatR;
using Microsoft.EntityFrameworkCore;

namespace __PREFIX__.Infrastructure.Persistence;

public sealed class __MODULE__DbContext(
    DbContextOptions<__MODULE__DbContext> options,
    IClock clock,
    ICurrentActor actor,
    IPublisher? publisher = null,
    IDomainEventOutboxDispatcher? outboxDispatcher = null)
    : ModuleDbContextBase(options, clock, actor, publisher, outboxDispatcher), I__MODULE__UnitOfWork
{
    public const string SchemaName = "__SCHEMA__";
    protected override string ModuleSchema => SchemaName;

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(__MODULE__DbContext).Assembly);
    }
}
'@

$files["$prefix.Infrastructure/DependencyInjection.cs"] = Expand-Template @'
using __PREFIX__.Application.Abstractions.Persistence;
using __PREFIX__.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace __PREFIX__.Infrastructure;

public static class DependencyInjection
{
    public static IServiceCollection Add__MODULE__Infrastructure(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        var connectionString = configuration.GetConnectionString("Default")
            ?? throw new InvalidOperationException("ConnectionStrings:Default is required.");

        services.AddDbContext<__MODULE__DbContext>(options =>
            options.UseSqlServer(connectionString, sql =>
                sql.MigrationsHistoryTable("__EFMigrationsHistory", __MODULE__DbContext.SchemaName)));

        services.AddScoped<I__MODULE__UnitOfWork>(sp => sp.GetRequiredService<__MODULE__DbContext>());
        return services;
    }
}
'@

$files["$prefix.Presentation/$prefix.Presentation.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.Presentation</RootNamespace>
  </PropertyGroup>
  <ItemGroup>
    <FrameworkReference Include="Microsoft.AspNetCore.App" />
  </ItemGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Application/__PREFIX__.Application.csproj" />
    <ProjectReference Include="../__PREFIX__.Contracts/__PREFIX__.Contracts.csproj" />
    <ProjectReference Include="../../../BuildingBlocks/__PROJECT__.BuildingBlocks.Presentation/__PROJECT__.BuildingBlocks.Presentation.csproj" />
  </ItemGroup>
</Project>
'@

$files["$prefix.Presentation/DependencyInjection.cs"] = Expand-Template @'
using __PROJECT__.BuildingBlocks.Presentation.Endpoints;
using Microsoft.Extensions.DependencyInjection;

namespace __PREFIX__.Presentation;

public static class DependencyInjection
{
    public static IServiceCollection Add__MODULE__Presentation(this IServiceCollection services)
    {
        // Register each IEndpoint explicitly: services.AddSingleton<IEndpoint, MyEndpoint>();
        return services;
    }
}
'@

$files["$prefix.UnitTests/$prefix.UnitTests.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.UnitTests</RootNamespace>
    <IsPackable>false</IsPackable>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Domain/__PREFIX__.Domain.csproj" />
    <ProjectReference Include="../__PREFIX__.Application/__PREFIX__.Application.csproj" />
  </ItemGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.NET.Test.Sdk" />
    <PackageReference Include="xunit" />
    <PackageReference Include="xunit.runner.visualstudio">
      <PrivateAssets>all</PrivateAssets>
      <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
    </PackageReference>
    <PackageReference Include="FluentAssertions" />
    <PackageReference Include="NSubstitute" />
  </ItemGroup>
</Project>
'@

$files["$prefix.IntegrationTests/$prefix.IntegrationTests.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.IntegrationTests</RootNamespace>
    <IsPackable>false</IsPackable>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Infrastructure/__PREFIX__.Infrastructure.csproj" />
    <ProjectReference Include="../__PREFIX__.Presentation/__PREFIX__.Presentation.csproj" />
    <ProjectReference Include="../__PREFIX__.Application/__PREFIX__.Application.csproj" />
    <ProjectReference Include="../__PREFIX__.Contracts/__PREFIX__.Contracts.csproj" />
  </ItemGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.NET.Test.Sdk" />
    <PackageReference Include="xunit" />
    <PackageReference Include="xunit.runner.visualstudio">
      <PrivateAssets>all</PrivateAssets>
      <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
    </PackageReference>
    <PackageReference Include="FluentAssertions" />
    <PackageReference Include="Testcontainers.MsSql" />
    <PackageReference Include="Testcontainers.RabbitMq" />
  </ItemGroup>
</Project>
'@

$files["$prefix.ArchitectureTests/$prefix.ArchitectureTests.csproj"] = Expand-Template @'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>__PREFIX__.ArchitectureTests</RootNamespace>
    <IsPackable>false</IsPackable>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../__PREFIX__.Domain/__PREFIX__.Domain.csproj" />
    <ProjectReference Include="../__PREFIX__.Application/__PREFIX__.Application.csproj" />
    <ProjectReference Include="../__PREFIX__.Contracts/__PREFIX__.Contracts.csproj" />
    <ProjectReference Include="../__PREFIX__.Infrastructure/__PREFIX__.Infrastructure.csproj" />
    <ProjectReference Include="../__PREFIX__.Presentation/__PREFIX__.Presentation.csproj" />
  </ItemGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.NET.Test.Sdk" />
    <PackageReference Include="xunit" />
    <PackageReference Include="xunit.runner.visualstudio">
      <PrivateAssets>all</PrivateAssets>
      <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
    </PackageReference>
    <PackageReference Include="FluentAssertions" />
    <PackageReference Include="NetArchTest.Rules" />
  </ItemGroup>
</Project>
'@

$files["$prefix.ArchitectureTests/Dependencies/${ModuleName}ArchitectureRulesTests.cs"] = Expand-Template @'
using __PROJECT__.BuildingBlocks.Domain.Abstractions;
using __PREFIX__.Domain;
using FluentAssertions;
using NetArchTest.Rules;
using Xunit;

namespace __PREFIX__.ArchitectureTests.Dependencies;

public sealed class __MODULE__ArchitectureRulesTests
{
    [Fact]
    public void Domain_ShouldNotDependOn_Application_Infrastructure_Presentation_Or_ExternalSdks()
    {
        var result = Types.InAssembly(typeof(__MODULE__DomainAssemblyMarker).Assembly)
            .ShouldNot()
            .HaveDependencyOnAny(
                "__PREFIX__.Application",
                "__PREFIX__.Infrastructure",
                "__PREFIX__.Presentation",
                "Microsoft.EntityFrameworkCore",
                "MediatR",
                "RabbitMQ.Client")
            .GetResult();

        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Application_ShouldNotDependOn_Infrastructure_Or_Presentation()
    {
        var result = Types.InAssembly(typeof(__PREFIX__.Application.DependencyInjection).Assembly)
            .ShouldNot()
            .HaveDependencyOnAny(
                "__PREFIX__.Infrastructure",
                "__PREFIX__.Presentation",
                "Microsoft.EntityFrameworkCore")
            .GetResult();

        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void AllAggregateRoots_MustImplement_IAuditable_And_ISoftDeleted()
    {
        var result = Types.InAssembly(typeof(__MODULE__DomainAssemblyMarker).Assembly)
            .That()
            .Inherit(typeof(AggregateRoot))
            .Should()
            .ImplementInterface(typeof(IAuditable))
            .And()
            .ImplementInterface(typeof(ISoftDeleted))
            .GetResult();

        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Module_ShouldNotDependOn_OtherModulesInternalLayers()
    {
        var moduleAssemblies = new[]
        {
            typeof(__MODULE__DomainAssemblyMarker).Assembly,
            typeof(__PREFIX__.Application.DependencyInjection).Assembly,
            typeof(__PREFIX__.Infrastructure.DependencyInjection).Assembly,
            typeof(__PREFIX__.Presentation.DependencyInjection).Assembly
        };

        var forbiddenRefs = moduleAssemblies
            .SelectMany(a => a.GetReferencedAssemblies())
            .Select(r => r.Name ?? string.Empty)
            .Where(name =>
                name.StartsWith("__PROJECT__.Modules.", StringComparison.Ordinal) &&
                !name.StartsWith("__PREFIX__.", StringComparison.Ordinal) &&
                !name.EndsWith(".Contracts", StringComparison.Ordinal))
            .Distinct()
            .ToArray();

        forbiddenRefs.Should().BeEmpty("cross-module dependencies may only target *.Contracts assemblies");
    }
}
'@

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
foreach ($relativePath in $files.Keys) {
    $fullPath = Join-Path $moduleRoot $relativePath
    if ($DryRun) {
        Write-Output "[DRY-RUN] Would create: $fullPath"
        continue
    }

    $parentDir = Split-Path -Parent $fullPath
    if (-not (Test-Path $parentDir)) {
        New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
    }
    [System.IO.File]::WriteAllText($fullPath, $files[$relativePath], $utf8NoBom)
    Write-Output "Created: $fullPath"
}

Write-Output "Summary: $($files.Count) files prepared for module '$prefix' (schema: '$SchemaName', DryRun=$DryRun)."
