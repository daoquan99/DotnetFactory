---
name: dotnet-desktop-packaging-interop
description: >-
  Safely call native Win32/C/C++ libraries from .NET using LibraryImport/DllImport and SafeHandle,
  and package/distribute Windows Desktop (WPF/WinForms) apps via Single-File, MSIX, or Velopack
  with High-DPI manifests and secure local storage.
license: MIT
---

# Desktop Native Interop (`LibraryImport`/P/Invoke) & Windows Packaging

> Interop patterns adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-advanced/dotnet-pinvoke`, MIT).

## 1. Safe Native Interop (`LibraryImport` vs `DllImport`)

- On **.NET 7+**, prefer source-generated **`[LibraryImport]`** (compile-time marshalling, Native AOT & trim safe); use `[DllImport]` only when targeting `.NET Framework`. For Win32 APIs, consider `Microsoft.Windows.CsWin32` instead of hand-typing large Win32 headers.
- **Trust the C/C++ header** over informal blog/online docs when mapping signatures.
- **Critical C-to-.NET type traps (avoid crashes & stack corruption)**:

| C / Win32 Type | Safe .NET Type | Trap to Avoid |
| :--- | :--- | :--- |
| C `long` | `CLong` (with `[assembly: DisableRuntimeMarshalling]`) | Never `int` or `long` (32-bit on Windows vs 64-bit on Linux/macOS) |
| `size_t` | `nuint` (.NET 8+) / `UIntPtr` | Never `ulong` (corrupts stack on 32-bit) |
| Win32 `BOOL` | `int` (or `[MarshalAs(UnmanagedType.Bool)] bool`) | Win32 `BOOL` is 4 bytes, C99 `bool` is 1 byte (`UnmanagedType.U1`) |
| `HANDLE`, `HWND`, native pointers | Subclass **`SafeHandle`** (`SafeHandleZeroOrMinusOneIsInvalid`) | Avoid raw `IntPtr` (leaks native resources on exceptions) |
| `LPWSTR` / `char*` | Explicit `StringMarshalling = StringMarshalling.Utf16` or `Utf8` | Ambiguous ANSI/Unicode marshalling garbles strings |

- Always check `Marshal.GetLastPInvokeError()` (with `SetLastError = true`) immediately after a failing Win32 call, and verify buffer ownership (who allocates and who frees).

## 2. Desktop Distribution & Auto-Update Strategy

| Distribution Target | Recommended Packaging | Notes |
| :--- | :--- | :--- |
| Internal / portable xcopy tool | Self-contained **Single-File** (`PublishSingleFile=true`, `SelfContained=true`, `RuntimeIdentifier=win-x64`) | Replace `Assembly.Location` with `AppContext.BaseDirectory`! |
| Windows Store / Enterprise Intune | **MSIX** (`Windows Application Packaging Project`) | Clean install/uninstall, sandboxed AppData virtualization, requires Authenticode signing |
| Commercial / frequent auto-updates | **Velopack** (modern successor to Squirrel) | Fast delta updates, no admin privileges required, clean GitHub Releases integration |

## 3. Desktop Security & Configuration Hygiene

- **Never bundle admin DB connection strings or private API keys** inside client desktop apps (binaries & `appsettings.json` on end-user machines can always be extracted/decompiled). Call a backend API with user authentication instead.
- Store per-user settings under `Environment.SpecialFolder.LocalApplicationData` (never write to `Program Files`!), and protect local user tokens with Windows DPAPI (`ProtectedData.Protect(..., DataProtectionScope.CurrentUser)`).
- Include `app.manifest` with explicit DPI awareness (`PerMonitorV2` when verified) and `asInvoker` execution level unless admin elevation is strictly required.

## Verification

- Run `dotnet publish -c Release -r win-x64` to verify packaging/single-file output cleanly; for P/Invoke wrappers, write unit/integration tests covering valid calls, error codes (`SetLastError`), null/invalid handles, and `SafeHandle` disposal.
