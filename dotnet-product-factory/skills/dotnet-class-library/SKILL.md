---
name: dotnet-class-library
description: >-
  Use this skill when building or maintaining reusable .NET Class Libraries, SDKs, or NuGet
  packages with clean Public API design, SemVer compatibility, multi-targeting, Trimming/AOT
  safety, minimal dependencies, SourceLink, and deterministic NuGet packaging.
---

# Phát Triển .NET Class Library & NuGet Package

Đọc [rules/AGENTS.md](../../rules/AGENTS.md). Với `projectType = class-library`, **không** áp cấu trúc 8-project Web API / EF Core / Outbox; giữ thư viện tối giản, ổn định bề mặt API và ít phụ thuộc nhất có thể.

## 1. Cấu trúc Solution gọn nhẹ

- `src/<LibraryName>/<LibraryName>.csproj` — code thư viện chính (tách `*.Abstractions` chỉ khi thực sự có nhiều provider/plugin độc lập).
- `tests/<LibraryName>.UnitTests/` — unit test (xUnit + AwesomeAssertions/Shouldly/FluentAssertions bản OSS).
- `benchmarks/<LibraryName>.Benchmarks/` *(tùy chọn, BenchmarkDotNet)* — khi thư viện xử lý hot path / parser / serialization.
- `samples/` *(tùy chọn)* — ví dụ chạy thực tế chứng minh trải nghiệm consumer API.

## 2. Thiết kế Public API & Tương thích ngược (SemVer)

- **Đóng kín mặc định (`internal`)**: Chỉ gắn `public` cho contract cần thiết; dùng `sealed` cho concrete class không thiết kế để kế thừa.
- **Tài liệu & kiểm soát Breaking Change**:
  - Bật `<GenerateDocumentationFile>true</GenerateDocumentationFile>` và viết XML docs đầy đủ cho mọi `public` type/member.
  - Khuyến nghị `Microsoft.CodeAnalysis.PublicApiAnalyzers` (`PublicAPI.Shipped.txt` / `PublicAPI.Unshipped.txt`) hoặc `<EnablePackageValidation>true</EnablePackageValidation>` để phát hiện breaking change trước khi phát hành minor/patch.
- **Async, Thread-Safety & Dependency Hygiene**:
  - Mọi phương thức I/O/async nhận `CancellationToken cancellationToken = default` và dùng `.ConfigureAwait(false)` trong toàn bộ code nội bộ thư viện (tránh deadlock trên WinForms/WPF/ASP.NET cũ).
  - Kiểm tra đầu vào bằng `ArgumentNullException.ThrowIfNull(...)` / `ArgumentException.ThrowIfNullOrWhiteSpace(...)`.
  - **Không kéo dependency nặng** (ASP.NET, EF Core, Newtonsoft.Json) nếu `System.Text.Json` / BCL đã đủ. Tách tích hợp DI sang `Microsoft.Extensions.DependencyInjection.Abstractions` (tránh kéo cả `Hosting` nếu không cần).

## 3. Multi-Targeting, Trimming & Native AOT

- Chọn `<TargetFrameworks>` hợp lý theo consumer (vd. `net8.0;net10.0`, hoặc thêm `netstandard2.0` chỉ khi cần hỗ trợ .NET Framework).
- Bật `<IsTrimmable>true</IsTrimmable>` và `<IsAotCompatible>true</IsAotCompatible>` (trên .NET 8+); ưu tiên Source Generators (`[JsonSerializable]`, `[GeneratedRegex]`, `[LoggerMessage]`) thay vì reflection động.

## 4. Đóng gói NuGet & Kiểm chứng

- Cấu hình đầy đủ trong `.csproj` / `Directory.Build.props`: `PackageId`, `Version` (SemVer), `Authors`, `Description`, `PackageLicenseExpression`, `PackageReadmeFile`, `RepositoryUrl`, `Deterministic=true`, `ContinuousIntegrationBuild` (trên CI), `IncludeSymbols=true`, `SymbolPackageFormat=snupkg`, `EmbedUntrackedSources=true` (SourceLink).
- **Kiểm chứng bắt buộc**:
  1. `dotnet test -c Release` chạy pass trên **tất cả** target frameworks trong `<TargetFrameworks>`.
  2. `dotnet pack -c Release` không có cảnh báo Trimming/AOT/PackageValidation (`IL2xxx`/`IL3xxx`/`CP0xxx`).
  3. Kiểm tra nội dung `.nupkg` sinh ra (chỉ chứa DLL + README + XML docs cần thiết, không dính file thừa/secret).
