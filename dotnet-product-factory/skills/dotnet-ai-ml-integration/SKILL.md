---
name: dotnet-ai-ml-integration
description: >-
  Select and implement AI/ML capabilities in .NET 8+ applications using Microsoft.Extensions.AI
  (IChatClient, IEmbeddingGenerator), Microsoft Agent Framework, ML.NET, VectorData RAG pipelines,
  ONNX Runtime, and OllamaSharp with strict security, retry, and cost guardrails.
license: MIT
---

# .NET AI & ML Integration Guide

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-ai/technology-selection`, MIT).

## 1. Choose the Right Technology First

| Task | Recommended Stack | Why |
| :--- | :--- | :--- |
| Tabular classification, regression, clustering, anomaly detection | **ML.NET (`Microsoft.ML`)** | Fast, deterministic (seeded), local, zero LLM token cost |
| Single-turn LLM generation, summarization, structured extraction | **Microsoft.Extensions.AI (`IChatClient`)** | Provider-agnostic DI abstraction (`OpenAI`, `Azure.AI.OpenAI`, `OllamaSharp`) |
| Multi-step tool/function calling, agent loops, multi-agent workflows | **Microsoft Agent Framework (`Microsoft.Agents.AI`)** on MEAI | Built-in tool dispatch, iteration caps, durable orchestration |
| Semantic search / RAG / vector storage | **`Microsoft.Extensions.VectorData.Abstractions` (MEVD)** + `IEmbeddingGenerator` | Provider-agnostic vector store (pgvector, Qdrant, SQL, Azure AI Search, Redis) |
| Local / air-gapped LLM inference | **`OllamaSharp`** behind `IChatClient` | Privacy-preserving, zero per-token API cost |
| Pre-trained custom ML / vision / audio models | **ONNX Runtime (`Microsoft.ML.OnnxRuntime`)** | Hardware-accelerated, format-agnostic inference |

**Critical rule:** Never call an LLM for deterministic tabular problems ML.NET solves cleanly, and never use archived Accord.NET.

## 2. Mandatory Guardrails per Stack

- **MEAI (`IChatClient`)**:
  - Register concrete providers behind `AddChatClient(...)` in DI; business logic depends ONLY on `IChatClient` (never mix raw `HttpClient` OpenAI calls with MEAI).
  - Pin explicit model IDs, set `Temperature` and `MaxOutputTokens` in `ChatOptions`, wrap with retry/timeout resilience, and validate structured outputs against a schema with safe fallback handling.
  - **Secrets**: Load API keys exclusively from `user-secrets`, environment variables, or Key Vault — **never** commit `sk-...` keys into `appsettings.json`.
- **Agentic (`Microsoft.Agents.AI`)**:
  - Never hand-roll unbounded tool-calling `while` loops — set strict `MaximumIterations` and token/cost ceilings; register typed tools via `AIFunctionFactory.Create`; log actions without raw PII/secrets.
- **RAG & Embeddings**:
  - Use semantic chunking (not blind fixed character cuts), cache embeddings from `IEmbeddingGenerator`, enforce a **minimum similarity threshold**, preserve **source attribution**, and filter vector queries by the project's `tenancyMode` (`<TenantKey>` or `OwnerUserId`) to prevent cross-tenant RAG data leakage!
- **ML.NET**:
  - Pass a fixed seed `new MLContext(seed: 42)`, evaluate on held-out `TrainTestSplit`, and serve predictions in ASP.NET Core via **`PredictionEnginePool<TIn, TOut>`** (never singleton `PredictionEngine`, which is not thread-safe!).

## Verification

- Unit test prompt/tool handlers and schema fallback paths using a mock/fake `IChatClient` (never hit paid live LLM APIs inside automated unit test suites).
- Verify no API keys appear in repo files, logs, or OpenAPI examples.
