---
title: "Architecture Overview"
tags: [concept, architecture]
date: 2026-04-13
sources: 1
status: developing
---

# 00 — Overview

**Goal**: Run `gemma4:e2b` (Gemma 4 E2B instruction-tuned) locally via llama.cpp in Docker,
with all supported capabilities accessible over a standard OpenAI-compatible HTTP API.

## What this repo is

A thin orchestration layer around the official llama.cpp server Docker image. No custom
code, no wrapper frameworks. Just:

- A Docker Compose file with service profiles for single-model and router modes
- Env files that map directly to llama.cpp server flags
- A router preset for multi-model routing (chat / embeddings / reranking) behind one port
- Scripts that verify every endpoint

## Host requirements

| Requirement                   | Minimum          | Notes                                                         |
|-------------------------------|------------------|---------------------------------------------------------------|
| OS                            | Linux            | Windows hosts are not supported by this container stack       |
| Docker                        | 24+              | Compose V2 required                                           |
| NVIDIA GPU                    | Any CUDA-capable | 8 GB+ VRAM recommended for E2B at Q4_K_M + 32K context       |
| NVIDIA Drivers                | 525+             | Required for CUDA 12 compatibility                            |
| NVIDIA Container Toolkit      | ≥ 1.14           | Allows containers to access the GPU                           |
| HuggingFace network access    | Required on first start | Model auto-downloads to a named Docker volume (~7.2 GB) |

## Architecture — single-model mode

```
Host :8080
    │
    ▼
llama-server container  (ghcr.io/ggml-org/llama.cpp:server-cuda)
    │
    ├── reads LLAMA_ARG_* env vars from env/gemma4-e2b.cuda.env
    ├── downloads ggml-org/gemma-4-E2B-it-GGUF + mmproj to hf_cache volume
    └── offloads all layers to NVIDIA GPU via nvidia-container-toolkit
```

## Architecture — router mode

```
Host :8080
    │
    ▼
llama-router container  (same image, no model flag → router process)
    │
    ├── reads LLAMA_ARG_MODELS_PRESET from config/models.ini
    │
    ├── Gemma 4 E2B child process   ← handles /v1/chat/completions
    ├── Embed model child process   ← handles /v1/embeddings
    └── Reranker child process      ← handles /v1/rerank
```

Router mode loads models on demand (autoload). Up to `LLAMA_ARG_MODELS_MAX` instances
run simultaneously; others are unloaded automatically.

## Directory structure

```
llamaRunner/
├── docker-compose.yml       # two profiles: server, router
├── .env.example             # copy to .env and fill in LLAMA_API_KEY
├── env/
│   ├── gemma4-e2b.cuda.env  # Gemma 4 E2B server flags (LLAMA_ARG_*)
│   └── router.env           # router mode flags
├── config/
│   └── models.ini           # per-model presets for router mode
├── certs/                   # TLS cert placement (gitignored, not committed)
│   └── README.md
├── models/                  # optional local GGUF override directory (read-only mount)
├── scripts/
│   ├── smoke-test.sh        # verify every API endpoint
│   └── bench.sh             # throughput measurement
└── wiki/
    ├── 00-overview.md       # this file
    ├── 01-model-mapping.md  # model identity, modalities, context window
    ├── 02-capabilities.md   # endpoint-by-endpoint support matrix
    ├── 03-operations.md     # startup, upgrades, model download, TLS
    └── 04-verification.md   # copy-paste curl commands for every endpoint
```

## Navigation

- [[01-model-mapping]] — what `gemma4:e2b` is, what modalities it exposes, VRAM guidance
- [[02-capabilities]] — endpoint-by-endpoint: what works, what requires a separate model
- [[03-operations]] — how to start, stop, upgrade, download models manually
- [[04-verification]] — copy-paste verification commands for each endpoint

## See also

- [[index]] — full wiki catalog
- [[01-model-mapping]] — model identity and VRAM requirements
- [[02-capabilities]] — what every endpoint does
- [[03-operations]] — operational runbooks
- [[log]] — change history
