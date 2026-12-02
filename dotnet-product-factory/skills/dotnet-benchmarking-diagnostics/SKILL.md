---
name: dotnet-benchmarking-diagnostics
description: >-
  Design, run, and interpret BenchmarkDotNet microbenchmarks and .NET runtime diagnostics
  (dotnet-trace, dotnet-counters, dotnet-dump) for CPU, GC/allocation, memory leak, and
  thread-pool starvation investigations.
license: MIT
---

# .NET Microbenchmarking & Runtime Diagnostics

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`microbenchmarking`, `analyzing-dotnet-performance`, `dotnet-trace-collect`, `dump-collect`, MIT).

Choose the right tool first:
- **Unknown bottleneck in a running app** → Runtime diagnostics (`dotnet-counters`, `dotnet-trace`, `dotnet-dump`) BEFORE optimizing code.
- **Comparing two concrete implementations / measuring allocations** → **BenchmarkDotNet (BDN)**.
- **Slow SQL / N+1** → Use [dotnet-performance-caching](../dotnet-performance-caching/SKILL.md) first.

## 1. BenchmarkDotNet Authoring Rules

- **Always define a comparison axis**: Before vs After, Implementation A vs B (`[Benchmark(Baseline = true)]`), Scale (`[Params(10, 1000)]`), or Runtimes (`--runtimes net8.0 net10.0`).
- **Prevent measurement bugs**:
  - **Return the computed value** from every `[Benchmark]` method to prevent JIT dead-code elimination (DCE).
  - **Store inputs in fields or `[Params]`**, never `const` or inline literals (prevents compile-time constant folding).
  - **Move initialization into `[GlobalSetup]`** (use `[IterationSetup]` only when state mutates per iteration).
  - **Never add manual `for` loops** inside benchmarks — BDN calibrates invocation count automatically.
  - Attach `[MemoryDiagnoser]` to expose GC Gen0/Gen1/Gen2 and allocated bytes per op.
- **Cost & Output Control**:
  - Pass `args` into `BenchmarkSwitcher.FromAssembly(...).Run(args)` or `BenchmarkRunner.Run<T>(args)` so CLI flags work.
  - Validate fast with `--job Dry` (<1s/case) → iterate with `--job Short` (5–8s) → capture final numbers with default job (15–25s/case).
  - Always filter and redirect verbose console output so logs stay readable:
    ```powershell
    dotnet run -c Release -- --filter "*TargetMethod*" --job Short --noOverwrite > benchmark.log 2>&1
    ```
  - Read the compact Markdown summary in `BenchmarkDotNet.Artifacts/results/*-report-github.md`.

## 2. Runtime Diagnostics Workflow (CPU, Memory, Hangs)

1. **Live triage (`dotnet-counters monitor -p <pid>`)**: Check `% Time in GC`, `Allocation Rate`, `Gen 2 GC Count`, `ThreadPool Queue Length`, `Lock Contention Count`, and `Exception Count`.
2. **CPU / Allocation trace (`dotnet-trace collect -p <pid> --duration 00:00:30 --profile cpu-sampling`)**: Capture production-safe EventPipe `.nettrace` (or `--profile gc-verbose` for allocation stacks).
3. **Memory leak / Hang (`dotnet-dump collect -p <pid>` → `dotnet-dump analyze`)**:
   - Leak: `dumpheap -stat` → `gcroot <addr>` to find the root keeping objects alive (often undisposed events, static caches, or unclosed timers/circuits).
   - Hang/deadlock: `clrthreads`, `parallelstacks`, `syncblk`.

## Verification

- Report exact machine/TFM/build configuration (`Release`), baseline vs candidate Mean & Allocated bytes, and distinguish measured runtime evidence from code-only hypotheses.
