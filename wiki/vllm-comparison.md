---
title: "llama.cpp vs vLLM — Backend Comparison"
tags: [concept, architecture, api]
date: 2026-04-14
sources: 2
status: developing
---

# llama.cpp vs vLLM — Backend Comparison

This stack currently uses **llama.cpp** as the inference backend. vLLM is a popular
alternative with different tradeoffs. This page compares the two for the llamaRunner
use case (Gemma 4 E2B, Docker, single-node GPU).

> [!source] Source: vLLM documentation, 2026-04-14 (v0.19.0)
> Fetched from docs.vllm.ai/en/latest/features/structured_outputs.html and
> docs.vllm.ai/en/latest/models/supported_models.html

---

## Gemma 4 support

Both backends support Gemma 4 E2B:

| Capability | llama.cpp | vLLM |
|---|---|---|
| Text generation | ✅ | ✅ (`gemma4`) |
| Multimodal (image) | ✅ via mmproj | ✅ (`gemma4_mm`) |
| Multimodal (audio) | ⚠️ experimental | ⚠️ ([!gap] needs verification) |
| Thinking / reasoning | ✅ auto-detect from template | ✅ `gemma4_reasoning_parser` |
| Tool / function calling | ✅ Jinja template | ✅ `gemma4_tool_parser` |
| LoRA adapters | ✅ per-request | ✅ (`gemma4`) |
| Speculative decoding | ⚠️ via draft model | ⚠️ via draft model |
| RoPE scaling | ✅ native | ✅ `gemma4_rope` |

> [!unverified]
> vLLM audio multimodal support for Gemma 4 specifically was not confirmed — only Gemma 3n
> (`gemma3n_mm`) had text+image+audio listed for `Gemma3nForConditionalGeneration`.

---

## Model weights format

| | llama.cpp | vLLM |
|---|---|---|
| Format | GGUF | HuggingFace (safetensors / PyTorch) |
| Source | `ggml-org/gemma-4-E2B-it-GGUF` | `google/gemma-4-e2b-it` (or quantized HF) |
| Quantization | GGUF quants (Q4_K_M, Q8_0, F16, etc.) | bitsandbytes, AWQ, GPTQ, FP8 |
| VRAM for Q4_K_M (~3B) | ~2–3 GB | ~6–8 GB (BF16 baseline; need AWQ/GPTQ to match GGUF size) |

> [!analysis]
> For a 3B model, GGUF Q4_K_M is the most VRAM-efficient option available.
> vLLM's GGUF support is limited; AWQ is the practical vLLM equivalent.

---

## Structured outputs

### llama.cpp

| Feature | Mechanism | Field |
|---|---|---|
| JSON schema | Native xgrammar integration | `response_format: {type: json_schema, json_schema: {...}}` |
| Free JSON | `response_format: {type: json_object}` | same field |
| GBNF grammar | llama.cpp-native format | `grammar` in `/completion` or `/v1/completions` |
| Regex | Via GBNF | `grammar` (write regex as GBNF rule) |

### vLLM (v0.19.0)

| Feature | Available backends |
|---|---|
| `json` | xgrammar ✅, guidance ✅, outlines ✅, lm-format-enforcer ✅ |
| `json_schema` | xgrammar ✅, guidance ✅, outlines ✅, lm-format-enforcer ✅ |
| `regex` | xgrammar ✅, guidance ✅, outlines ✅, lm-format-enforcer ✅ |
| `choice` (enum) | xgrammar ✅, guidance ✅, outlines ✅, lm-format-enforcer ✅ |
| `grammar` (EBNF/GBNF) | guidance ✅, outlines ✅ (xgrammar ❌) |
| `structural_tag` | xgrammar ✅ |

Default vLLM backend: `xgrammar`. Override via `--structured-outputs-config.backend`.

> [!source] vLLM structured outputs, 2026-04-14
> Old `guided_json`, `guided_regex` etc. fields were removed in v0.12.0. Current API
> uses the `structured_outputs` field (matches OpenAI Structured Outputs spec).

**Summary**: both backends support JSON schema constraining. vLLM offers more backend
flexibility (choose between xgrammar, guidance, outlines, lm-format-enforcer).
llama.cpp offers GBNF grammar (a superset of regex) natively in non-OAI endpoints.

---

## Throughput & batching

| | llama.cpp | vLLM |
|---|---|---|
| Continuous batching | ✅ | ✅ (optimized PagedAttention) |
| PagedAttention | ❌ | ✅ — vLLM's primary advantage |
| Tensor parallelism | Limited | ✅ multi-GPU |
| Pipeline parallelism | ❌ | ✅ |
| Best-for | Single-user / dev / low VRAM | High-concurrency / multi-user / production |

> [!analysis]
> For a single-user local dev setup (this stack's primary use case), llama.cpp's
> throughput is generally sufficient. vLLM's PagedAttention provides significant gains
> at >4 concurrent users. Switch to vLLM if sustained QPS > 5–10 concurrent requests.

---

## API compatibility

Both expose an OpenAI-compatible HTTP API. llama.cpp additionally provides:

- Anthropic Messages API (`POST /v1/messages`)
- Non-OAI endpoints: `/completion`, `/infill`, `/tokenize`, `/detokenize`, `/apply-template`
- Slot-level introspection: `GET /slots`, `GET /props`

vLLM additionally provides:
- Pooling / embedding API with more backends
- Disaggregated prefill (prefill/decode separation, experimental)
- Metrics via OpenTelemetry in addition to Prometheus

---

## Migration considerations

If migrating this stack from llama.cpp → vLLM:

1. **Model weights**: download `google/gemma-4-e2b-it` safetensors (or AWQ quant) instead of GGUF
2. **VRAM**: expect higher baseline VRAM unless using AWQ/FP8 quantization
3. **Structured outputs API**: update `grammar` fields in client code — use `structured_outputs` instead
4. **Tool calling**: use `gemma4_tool_parser` in vLLM config
5. **Multimodal**: configure `gemma4_mm` model; verify audio support separately
6. **Embeddings / reranking**: vLLM supports embeddings natively; reranking API differs
7. **Docker image**: replace `ghcr.io/ggerganov/llama.cpp:server-cuda` with `vllm/vllm-openai`

> [!gap]
> No benchmark comparison between llama.cpp Q4_K_M and vLLM AWQ for Gemma 4 E2B
> on this specific hardware has been run yet.

---

## See also

- [[02-capabilities]] — full endpoint matrix for the current llama.cpp stack
- [[01-model-mapping]] — Gemma 4 E2B model identity, GGUF source, VRAM tables
- [[00-overview]] — current system architecture
- [[03-operations]] — operational runbooks for the current llama.cpp stack
- [[index]] — full wiki catalog
