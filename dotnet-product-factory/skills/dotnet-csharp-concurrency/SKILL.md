---
name: dotnet-csharp-concurrency
description: >-
  Choose and implement the right C#/.NET concurrency primitive — from async/await and Task.WhenAll
  to Parallel.ForEachAsync, bounded System.Threading.Channels, PeriodicTimer, and SemaphoreSlim —
  while avoiding shared mutable state, lock-over-await, and thread-pool starvation.
license: MIT
---

# .NET Concurrency Patterns

> Adapted from [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) (`csharp-concurrency-patterns`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md). **Start simple, escalate only when required, and prefer designing away shared mutable state.**

## 1. Escalation Ladder (Choose the Simplest Safe Primitive)

| Workload | Primitive | Avoid |
| :--- | :--- | :--- |
| Standard I/O (HTTP, SQL, file) | `async` / `await` + `CancellationToken` | `.Result`, `.Wait()`, `Task.Run` wrapping async I/O |
| Independent parallel I/O calls | `Task.WhenAll(...)` / `Task.WhenEach(...)` (.NET 9+) | Sequential `await` loops or shared `DbContext` across parallel tasks |
| CPU-bound collection processing | `Parallel.ForEachAsync` with explicit `MaxDegreeOfParallelism` | Unbounded `Task.WhenAll(items.Select(...))` |
| Producer / Consumer work queue | Bounded `System.Threading.Channels.Channel<T>` | `ConcurrentQueue` + polling `Task.Delay` loop |
| Recurring background ticks | `PeriodicTimer` in `BackgroundService` | `System.Timers.Timer` / `while` + `Task.Delay` drift |
| Bounded concurrency gate | `SemaphoreSlim` (always `try { ... } finally { sem.Release(); }`) | `lock` across `await` (illegal/deadlock-prone) |
| Shared state protection (last resort) | Immutability → `ConcurrentDictionary` → `Channel<T>` → `System.Threading.Lock` (.NET 9+) / `lock` | Holding locks across I/O or external calls |

## 2. Bounded Channels for Producer/Consumer Pipelines

```csharp
private readonly Channel<WorkItem> _channel = Channel.CreateBounded<WorkItem>(
    new BoundedChannelOptions(capacity: 256)
    {
        FullMode = BoundedChannelFullMode.Wait,
        SingleReader = true,
        SingleWriter = false
    });

public ValueTask EnqueueAsync(WorkItem item, CancellationToken ct)
    => _channel.Writer.WriteAsync(item, ct);

public async Task ConsumeAsync(CancellationToken ct)
{
    await foreach (var item in _channel.Reader.ReadAllAsync(ct))
    {
        await HandleWithFreshDiScopeAsync(item, ct);
    }
}
```

- Always bound channels in production to apply backpressure and prevent unbounded memory growth.
- Call `_channel.Writer.TryComplete()` on graceful shutdown so consumers drain cleanly.

## 3. Non-Negotiable Async Safety Rules

- **Propagate `CancellationToken`** through every async boundary; use `ConfigureAwait(false)` inside reusable class libraries.
- **Never use `async void`** except top-level UI event handlers (and even there, immediately delegate to a `Task`-returning method wrapped in `try/catch/finally`).
- **Never share a single EF Core `DbContext`** across `Task.WhenAll` or `Parallel.ForEachAsync` branches — create a fresh DI scope or `IDbContextFactory<T>` per concurrent unit of work.
- **Avoid `Task.Factory.StartNew`** without `TaskScheduler.Default` + `Unwrap()`; prefer `Task.Run` when offloading genuine CPU work.

## Verification

- Write concurrency tests covering cancellation mid-flight, bounded-channel backpressure, and `SemaphoreSlim` release on exception (no arbitrary `Task.Delay` sleeps — synchronize via `TaskCompletionSource`).
