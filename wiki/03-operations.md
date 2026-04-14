---
title: "Operations Runbook"
tags: [runbook, ops]
date: 2026-04-13
sources: 2
status: developing
---

# 03 — Operations

## Prerequisites (one-time setup)

### 1. Verify GPU access in Docker

```bash
docker run --rm --gpus all nvidia/cuda:12.0-base-ubuntu20.04 nvidia-smi
```

Expected: `nvidia-smi` output listing your GPU. If this fails, install
[NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)
before proceeding.

### 2. Configure environment

```bash
cp .env.example .env
```

Open `.env` and set a strong `LLAMA_API_KEY`. All other defaults are safe for a first
start. Optionally set `HF_TOKEN` if you need gated models (Gemma 4 E2B is public and
does not require one).

---

## Starting the stack

### Single-model mode (Gemma 4 E2B only)

```bash
docker compose --profile server up -d
docker compose --profile server logs -f llama-server
```

**First start downloads ~7.2 GB** to the `llamarunner_hf_cache` Docker volume.
Watch the logs for `all slots are idle` — that confirms the model is loaded and
ready to serve requests.

### Router mode (chat + embeddings + reranking)

```bash
docker compose --profile router up -d
docker compose --profile router logs -f llama-router
```

In router mode the router process starts in seconds. Models load on first matching
request (autoload). Expect 30–120 seconds of latency on the first request to each
model as it downloads and loads into VRAM.

To run router mode immediately after using single-model mode, stop the other profile
first to avoid port conflicts:

```bash
docker compose --profile server down
docker compose --profile router up -d
```

---

## Stopping the stack

```bash
docker compose --profile server down    # single-model
docker compose --profile router down    # router
```

Add `-v` if you also want to remove the named volumes (this deletes cached models):

```bash
docker compose --profile server down -v    # destroys model cache
```

---

## Restart with updated configuration

```bash
docker compose --profile server down && docker compose --profile server up -d
```

Docker Compose re-reads env files on every `up`. No rebuild needed.

---

## Upgrading llama.cpp

Edit `LLAMA_IMAGE` in `.env` to pin a specific build tag, then restart:

```bash
# Example: pin to build b8780
LLAMA_IMAGE=ghcr.io/ggml-org/llama.cpp:server-cuda-b8780
```

Available prebuilt image tags:
- `server-cuda` — latest CUDA 12 build (rolls forward automatically)
- `server-cuda13` — latest CUDA 13 build
- `server-rocm` — AMD GPU
- `server-vulkan` — Vulkan backend

Specific build tags: https://github.com/ggml-org/llama.cpp/pkgs/container/llama.cpp

---

## Pre-downloading the model (optional)

If you want to populate the cache volume before the first live request:

```bash
docker run --rm -it \
  --gpus all \
  -v llamarunner_hf_cache:/root/.cache/huggingface \
  -e LLAMA_ARG_HOST=0.0.0.0 \
  -e LLAMA_ARG_PORT=8080 \
  ghcr.io/ggml-org/llama.cpp:server-cuda \
  --hf-repo ggml-org/gemma-4-E2B-it-GGUF \
  --no-warmup
```

Press Ctrl-C once log output stops scrolling (the model is downloaded and loaded).

---

## Changing quantization

Uncomment and set in `env/gemma4-e2b.cuda.env`:

```
LLAMA_ARG_HF_FILE=gemma-4-E2B-it-Q8_0.gguf
```

Available quantizations and their VRAM cost are documented in
`01-model-mapping.md#quantization-options`.

---

## Adjusting GPU layer offload

In `env/gemma4-e2b.cuda.env`:

```
LLAMA_ARG_N_GPU_LAYERS=all    # all layers on GPU — fastest, most VRAM
LLAMA_ARG_N_GPU_LAYERS=auto   # llama.cpp fits as many layers as VRAM allows
LLAMA_ARG_N_GPU_LAYERS=20     # exactly 20 layers on GPU, rest on CPU
```

If you see CUDA out-of-memory errors, reduce the value incrementally.

---

## Changing context window

In `env/gemma4-e2b.cuda.env`:

```
LLAMA_ARG_CTX_SIZE=65536    # larger window, more VRAM
LLAMA_ARG_CTX_SIZE=8192     # smaller window, less VRAM
```

See `01-model-mapping.md#context-window` for VRAM estimates.

---

## Viewing logs

```bash
docker compose --profile server logs -f
docker compose --profile server logs --tail 100
```

---

## Checking resource usage

```bash
docker stats                                              # container CPU/RAM
nvidia-smi                                                # GPU memory (run on host)
nvidia-smi dmon -s mu -d 2                               # realtime GPU util
```

---

## Prometheus metrics

`GET /metrics` returns Prometheus-compatible text:

```bash
curl -H "Authorization: Bearer $API_KEY" http://localhost:8080/metrics
```

Key metrics to watch:
- `llamacpp:kv_cache_usage_ratio` — KV cache utilisation (aim < 0.85)
- `llamacpp:prompt_tokens_seconds` — prompt processing throughput
- `llamacpp:predicted_tokens_seconds` — generation throughput
- `llamacpp:requests_processing` — in-flight requests

---

## Router: manually loading and unloading models

```bash
API_KEY=$(grep LLAMA_API_KEY .env | cut -d= -f2)

# Check what's loaded
curl -sf http://localhost:8080/models \
  -H "Authorization: Bearer $API_KEY" | jq '.data[] | {id: .id, status: .status.value}'

# Load embedding model explicitly
curl -sf http://localhost:8080/models/load \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "nomic-ai/nomic-embed-text-v1.5-GGUF"}'

# Unload Gemma to reclaim VRAM
curl -sf http://localhost:8080/models/unload \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "ggml-org/gemma-4-E2B-it-GGUF:Q4_K_M"}'
```

---

## Resetting the model cache

Deletes all cached model files. Models will re-download on next start.

```bash
docker volume rm llamarunner_hf_cache llamarunner_llama_cache
```

---

## TLS

See `certs/README.md` for certificate placement instructions and how to generate a
self-signed certificate for local testing.

---

## Rotating the API key

1. Edit `LLAMA_API_KEY` in `.env`
2. Restart: `docker compose --profile server down && docker compose --profile server up -d`

The old key is immediately invalidated on restart.

## See also

- [[00-overview]] — architecture and host requirements
- [[02-capabilities]] — endpoint matrix with auth requirements
- [[04-verification]] — verification commands to run after changes
- [[01-model-mapping]] — quantization and context tradeoffs
- [[index]] — full wiki catalog
