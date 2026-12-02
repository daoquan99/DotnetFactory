---
name: dotnet-aspire-testing-containers
description: >-
  Orchestrate .NET Aspire integration tests (DistributedApplicationTestingBuilder, xUnit
  IAsyncLifetime fixtures, Linux file-watcher fix, endpoint discovery) and publish zero-Dockerfile
  OCI container images using built-in .NET SDK container tooling (dotnet publish /t:PublishContainer).
license: MIT
---

# .NET Aspire Integration Testing & SDK Container Publishing

> Adapted from [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) (`aspire-integration-testing`, `sdk-container-publishing`, MIT).

## 1. Aspire Integration Testing (`Aspire.Hosting.Testing` + xUnit)

- **Critical Linux/CI inotify fix**: Starting multiple `IHost` instances exhausts file-watcher limits unless disabled in test assemblies:
  ```csharp
  internal static class TestEnvironmentInitializer
  {
      [ModuleInitializer]
      internal static void Initialize()
          => Environment.SetEnvironmentVariable("DOTNET_HOSTBUILDER__RELOADCONFIGONCHANGE", "false");
  }
  ```
- **Shared Fixture (`IAsyncLifetime` + `ICollectionFixture<T>`)**:
  - Build via `DistributedApplicationTestingBuilder.CreateAsync<Projects.MyApp_AppHost>([...])` (disable persistent volumes for clean ephemeral test runs).
  - Call `await _app.StartAsync(cts.Token)` and wait for readiness with `await _app.ResourceNotifications.WaitForResourceHealthyAsync("api", cts.Token)` before running tests.
  - **Never hardcode ports or URLs** — obtain clients via `_app.CreateHttpClient("api")` or `_app.GetEndpoint("api", "https")` (Aspire binds dynamic ports).
  - Always `await _app.DisposeAsync()` in `DisposeAsync()`.

## 2. Zero-Dockerfile Container Publishing (`dotnet publish /t:PublishContainer`)

Use the built-in .NET SDK container tooling when you do not need custom shell `RUN` steps (no local Docker daemon required for registry or tarball builds):

```xml
<PropertyGroup>
  <ContainerRepository>my-org/my-service</ContainerRepository>
  <ContainerImageTags>$(VersionPrefix);latest</ContainerImageTags>
</PropertyGroup>
<ItemGroup>
  <ContainerPort Include="8080" Type="tcp" />
</ItemGroup>
```

- **Avoid tag drift**: Since .NET 8, omitting `ContainerImageTag(s)` tags only `latest`. Pass `-p:VersionPrefix=<semver>` in CI; never pass both `ContainerImageTag` and `ContainerImageTags` (`CONTAINER2008`).
- **Base image inference**: SDK automatically selects chiseled/non-root `aspnet`, `runtime`, or `runtime-deps` (for self-contained / `PublishAot=true`). For Windows containers, set `ContainerBaseImage` explicitly.
- **Three output modes**:
  1. Local daemon (default): `dotnet publish -c Release /t:PublishContainer`
  2. Registry push (CI): `dotnet publish -c Release /t:PublishContainer -p:ContainerRegistry=ghcr.io -p:VersionPrefix=1.2.0`
  3. Tarball for scanning/air-gapped deploy: `-p:ContainerArchiveOutputPath=./artifacts/image.tar.gz`
- **Multi-arch OCI index**: Set `<ContainerRuntimeIdentifiers>linux-x64;linux-arm64</ContainerRuntimeIdentifiers>`.

## Verification

- Aspire tests: verify `docker info` is ready before running; report `Not run (no Docker)` if unavailable.
- SDK containers: verify produced image/tarball tags, non-root user, exposed ports, and absence of secrets in image environment/layers.
