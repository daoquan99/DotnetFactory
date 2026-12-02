---
name: dotnet-test-quality-antipatterns
description: >-
  Audit .NET test suites and code changes for test anti-patterns, weak oracles, flakiness, and
  LLM reward-hacking ("slop") such as skipped tests, suppressed warnings, empty catch blocks,
  or un-awaited async assertions. Covers Verify snapshot testing and high-signal test discipline.
license: MIT
---

# .NET Test Quality, Anti-Patterns & Anti-Slop Audit

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`test-anti-patterns`, MIT) and [Aaronontheweb/dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills) (`slopwatch`, `snapshot-testing`, MIT).

Use during Phase 3 (`qa-verifier` & `security-code-reviewer`) and Phase 2 TDD to ensure tests verify **real invariants**, not hollow green checkmarks.

## 1. Critical Test Anti-Patterns (Automatic `BLOCKER`)

| Anti-Pattern | What to Look For | Proper Fix |
| :--- | :--- | :--- |
| **No assertions** | Executes SUT without any `Assert.*` / `.Should()` / mock verification | Assert exact observable return value, state change, or domain event |
| **Un-awaited async assertion** | `Assert.ThrowsAsync<T>(...)` without `await` inside `async Task` | Always `await Assert.ThrowsAsync<T>(...)` |
| **Self-referential / always-true** | `Assert.Equal(dto.Name, dto.Name)` or `true.Should().BeTrue()` | Compare against an independently known expected constant |
| **Weak mutation oracle** | `actual.Should().NotBe(oldValue)` (accepts any garbage value) | Assert the exact expected new state |
| **Weak transformation oracle** | Testing `Trim().ToUpperInvariant()` with `"INV-01"` (already normalized) | Supply unnormalized input `" inv-01 "` so a no-op implementation fails |
| **Swallowed exceptions / assert in catch** | `try { Act(); } catch { }` or `catch (Exception ex) { Assert.Fail(); }` | Use `await Assert.ThrowsAsync<SpecificException>(...)` |
| **Coverage touching** | Calling every public member in order only to inflate coverage metrics | Assert domain behavior, error codes, and edge boundaries |

## 2. Anti-Slop (LLM Reward-Hacking Rejection Checklist)

Reject any diff that introduces these shortcuts to force a green build/test:

- `[Fact(Skip = "...")]` or `[Theory(Skip = "...")]` added to hide a failing test.
- `#pragma warning disable` or `<NoWarn>` added to hide real compiler/nullability/AOT warnings.
- Empty `catch (Exception) { }` blocks swallowing failures.
- `await Task.Delay(1000)` / `Thread.Sleep(...)` masking race conditions or making tests slow/flaky.
- Direct `DateTime.UtcNow` / unseeded `new Random()` in tests instead of `FakeClock` / `FakeTimeProvider` / seeded `new Random(42)`.
- Inline `Version="1.2.3"` in `.csproj` bypassing Central Package Management (`Directory.Packages.props`).

## 3. High-Signal Testing Patterns

- **Avoid over-mocking**: If mock setup exceeds test logic or mocks internal collaborators you own, prefer real domain objects + in-process fakes or Testcontainers SQL.
- **Snapshot testing (`Verify.Xunit`)**: Ideal for complex generated SQL, serialized JSON contracts, email HTML, or ProblemDetails payloads; always scrub non-deterministic GUIDs/timestamps.
- **No shared mutable static state**: Never share unsynchronized `static` lists/dicts across parallel xUnit test classes.

## Verification

- Every test method verifies an exact oracle, covers both happy and failure/boundary paths, and passes deterministically when run individually (`--filter`) and in full parallel suite.
