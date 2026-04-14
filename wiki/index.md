---
title: "Wiki Index"
tags: [index]
date: 2026-04-14
sources: 0
status: mature
---

# Wiki Index

Content catalog for the llamaRunner wiki. Updated on every ingest or page change.
Read this first when answering any query — find the relevant pages, then drill into them.

---

## Architecture & Overview

| Page | Summary | Tags | Sources |
|------|---------|------|---------|
| [[00-overview]] | System architecture (single-model and router modes), host requirements, directory map | concept, architecture | 1 |
| [[01-model-mapping]] | Gemma 4 E2B identity, GGUF source, modalities, VRAM tables, quantization options | entity, model | 3 |

## Capabilities & API

| Page | Summary | Tags | Sources |
|------|---------|------|---------|
| [[02-capabilities]] | Full endpoint matrix (30+ endpoints), function calling, multimodal image/audio, embeddings, reranking, TLS | concept, api | 3 |
| [[vllm-comparison]] | llama.cpp vs vLLM tradeoffs: Gemma 4 support, structured outputs backends, VRAM, throughput, migration guide | concept, architecture, api | 2 |

## Operations

| Page | Summary | Tags | Sources |
|------|---------|------|---------|
| [[03-operations]] | Runbooks: GPU verification, start/stop, upgrade, context/quant changes, TLS, key rotation, metrics, router management | runbook, ops | 2 |
| [[04-verification]] | Copy-paste curl commands for every endpoint; smoke-test reference | runbook, testing | 1 |

---

## Quick navigation

- **First time setup** → [[03-operations]] § GPU verification → § .env setup → § Start
- **What endpoints exist?** → [[02-capabilities]]
- **What is gemma4:e2b exactly?** → [[01-model-mapping]]
- **Something broken?** → [[04-verification]] → run `scripts/smoke-test.sh`
- **Add a new model** → [[03-operations]] § Router load/unload + [[00-overview]] § Architecture
- **llama.cpp vs vLLM?** → [[vllm-comparison]]

---

*Maintained by LLM. Human: read, curate sources, ask questions. See [[CLAUDE.md]] for ingestion and lint procedures.*
