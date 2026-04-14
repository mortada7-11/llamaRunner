---
title: "Gemma 4 E2B — Model Mapping"
tags: [entity, model]
date: 2026-04-14
sources: 3
status: developing
---

# 01 — Model Mapping

## Ollama tag → llama.cpp GGUF

| Ollama tag     | llama.cpp HF repo                   | Default quant | Download size |
|----------------|-------------------------------------|---------------|---------------|
| `gemma4:e2b`   | `ggml-org/gemma-4-E2B-it-GGUF`      | Q8_0          | ~4.97 GB      |

> [!source] Source: ggml-org/gemma-4-E2B-it-GGUF file listing, 2026-04-14
> The repo contains **only two GGUF files**: `gemma-4-E2B-it-Q8_0.gguf` (4.97 GB)
> and `gemma-4-E2B-it-bf16.gguf` (9.31 GB). Q4_K_M, Q6_K, and F16 do not exist.
> mmproj files: `mmproj-gemma-4-E2B-it-Q8_0.gguf` (557 MB), `mmproj-gemma-4-E2B-it-bf16.gguf` (987 MB).

The model is **Gemma 4 E2B** — an instruction-tuned Mixture-of-Experts model from Google
DeepMind. The "E" in E2B means *effective* parameters at inference time (~2.3 B active),
not total (5.1 B including shared embeddings and encoder).

Architecture details:

| Property            | Value                              |
|---------------------|------------------------------------|
| Active parameters   | 2.3 B                              |
| Total parameters    | 5.1 B (with embeddings)            |
| Transformer layers  | 35                                 |
| Sliding window      | 512 tokens                         |
| Full context length | 128 K tokens                       |
| Vocabulary size     | 262 K                              |
| Vision encoder      | ~150 M params                      |
| Audio encoder       | ~300 M params                      |

## Modalities

| Modality       | Support                        | Notes                                                            |
|----------------|--------------------------------|------------------------------------------------------------------|
| Text input     | ✅ native                      |                                                                  |
| Image input    | ✅ via mmproj                  | Auto-downloaded alongside the model when using `-hf`             |
| Audio input    | ✅ experimental                | ~300 M audio encoder; subjective quality may vary by content     |
| Text output    | ✅ only output modality        |                                                                  |
| Thinking mode  | ✅ configurable                | Enabled by `<\|think\|>` token in system prompt; see below       |

## What Gemma 4 E2B does NOT own

These capabilities require a separate dedicated model loaded alongside Gemma in router mode:

| Capability   | Reason                                                              | Recommended model                    |
|--------------|---------------------------------------------------------------------|--------------------------------------|
| Embeddings   | Generative decoder models produce poor pooled representations       | `nomic-ai/nomic-embed-text-v1.5-GGUF` |
| Reranking    | Cross-encoder training required; Gemma is a decoder                 | `gpustack/bge-reranker-v2-m3-GGUF`   |

## mmproj (multimodal projector)

When loading via `--hf-repo ggml-org/gemma-4-E2B-it-GGUF`, llama.cpp automatically
downloads the `mmproj` GGUF alongside the main weights and attaches it.
You do **not** need `--mmproj` unless overriding with a local file.

`LLAMA_ARG_MMPROJ_AUTO=true` is set explicitly in `env/gemma4-e2b.cuda.env` to make
the intent visible even though it is the default.

## Context window

- **Maximum**: 128 K tokens
- **Default in this stack**: 32 768 tokens (balances VRAM cost against long-context coverage)
- To increase: change `LLAMA_ARG_CTX_SIZE` in `env/gemma4-e2b.cuda.env`

Context window VRAM scaling with Q8_0 weights + q8_0 KV cache (RTX 3060 Ti, 8 GB):

| Context  | Model+mmproj VRAM | KV cache VRAM (q8_0) | Total   | Fits 8 GB? |
|----------|-------------------|----------------------|---------|------------|
| 8 192    | ~5.6 GB           | ~0.3 GB              | ~5.9 GB | ✅          |
| 32 768   | ~5.6 GB           | ~1.1 GB              | ~6.7 GB | ✅ **default** |
| 65 536   | ~5.6 GB           | ~2.2 GB              | ~7.8 GB | ✅          |
| 131 072  | ~5.6 GB           | ~4.4 GB              | ~10 GB  | ❌ needs ≥12 GB |

## Sliding Window Attention (SWA)

Gemma 4 E2B uses a 512-token sliding window in half its attention layers.
For very long contexts: add `LLAMA_ARG_SWA_FULL=true` to disable sliding window
compression at the cost of additional VRAM.

## Recommended sampling parameters (from Google)

Per the official Gemma 4 guide — set these per request, not as hard server defaults:

```json
{ "temperature": 1.0, "top_p": 0.95, "top_k": 64 }
```

`LLAMA_ARG_TOP_K=64` is set as a server-level default in `env/gemma4-e2b.cuda.env`.
`temperature` and `top_p` are best set per-request.

## Thinking mode

To trigger the model's reasoning/thinking, include `<|think|>` at the start of the
system prompt:

```json
{ "role": "system", "content": "<|think|>You are a careful reasoning assistant." }
```

To disable thinking, omit the token. `LLAMA_ARG_REASONING=auto` (the default in this
stack) auto-detects from the Jinja template whether the model supports thinking.

## Quantization options

Available files in `ggml-org/gemma-4-E2B-it-GGUF` on Hugging Face:

| Filename                        | Size     | Quality         | Notes                  |
|---------------------------------|----------|-----------------|------------------------|
| `gemma-4-E2B-it-Q8_0.gguf`     | 4.97 GB  | Near-lossless   | **Only practical option for ≤8 GB VRAM** |
| `gemma-4-E2B-it-bf16.gguf`     | 9.31 GB  | Reference       | Needs ≥12 GB VRAM      |

Corresponding mmproj (vision/audio projector) files:

| Filename                            | Size    |
|-------------------------------------|---------|
| `mmproj-gemma-4-E2B-it-Q8_0.gguf`  | 557 MB  |
| `mmproj-gemma-4-E2B-it-bf16.gguf`  | 987 MB  |

llama.cpp auto-selects the matching mmproj when loading from HF (`--hf-repo`).

To switch to bf16, edit `env/gemma4-e2b.cuda.env`:
```
LLAMA_ARG_HF_FILE=gemma-4-E2B-it-bf16.gguf
```

## See also

- [[00-overview]] — system architecture
- [[02-capabilities]] — which endpoints this model supports
- [[03-operations]] § Changing quantization — how to switch quant at runtime
- [[04-verification]] — curl commands to test modalities
- [[index]] — full wiki catalog
