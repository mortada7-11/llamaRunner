---
title: "API Capabilities Matrix"
tags: [concept, api]
date: 2026-04-13
sources: 3
status: developing
---

# 02 — Capabilities

Endpoint coverage by operating mode. See `04-verification.md` for curl commands.

## Single-model mode (profile: server)

| Endpoint / Feature                          | Status | Notes                                                           |
|---------------------------------------------|--------|-----------------------------------------------------------------|
| `GET /health`                               | ✅     | Public — no API key required                                    |
| `GET /v1/models`                            | ✅     | Returns loaded model info                                       |
| `POST /v1/chat/completions`                 | ✅     | Full OAI-compatible chat; streaming supported                   |
| `POST /v1/responses`                        | ✅     | OAI Responses API (wraps chat completions)                      |
| `POST /v1/completions`                      | ✅     | OAI-compatible raw completions                                  |
| `POST /v1/messages`                         | ✅     | Anthropic Messages API compatible                               |
| `POST /v1/messages/count_tokens`            | ✅     | Anthropic token count (no generation)                           |
| `POST /completion`                          | ✅     | Non-OAI raw completion endpoint                                 |
| `POST /infill`                              | ✅     | Fill-in-the-middle for code (FIM)                               |
| `POST /tokenize`                            | ✅     | Tokenize text; optionally return piece strings                  |
| `POST /detokenize`                          | ✅     | Convert token IDs back to text                                  |
| `POST /apply-template`                      | ✅     | Apply chat template without running inference                   |
| Multimodal image input                      | ✅     | `image_url` content parts in chat; base64 or remote URL         |
| Multimodal audio input                      | ⚠️     | Experimental; quality varies by content type                    |
| Function calling / tool use                 | ✅     | Jinja templates enabled; use `tools:` field per request         |
| JSON schema constrained output              | ✅     | `response_format.json_schema` in chat completions request       |
| GBNF grammar constraints                    | ✅     | `grammar` field in completion requests                          |
| Per-request LoRA                            | ✅     | Mount adapters via `--lora`; set per-request `lora:` field      |
| Thinking / reasoning                        | ✅     | Auto-detect from Gemma 4 template; set via `<\|think\|>`        |
| Prompt caching                              | ✅     | Enabled by default; reuses KV cache across requests             |
| Continuous batching                         | ✅     | Enabled by default                                              |
| `GET /metrics`                              | ✅     | Prometheus-compatible; enabled by `LLAMA_ARG_ENDPOINT_METRICS`  |
| `GET /slots`                                | ✅     | Parallel decoding slot status                                   |
| `GET /props`                                | ✅     | Server properties and generation settings                       |
| `POST /v1/embeddings`                       | ⚠️     | Works if `LLAMA_ARG_EMBEDDINGS=true`, but use a dedicated model |
| `POST /v1/rerank`                           | ❌     | Requires dedicated reranker — use router mode                   |

## Router mode (profile: router)

All single-model endpoints are available, routed by the `"model"` field in the request
body. Additionally:

| Endpoint                | Notes                                                               |
|-------------------------|---------------------------------------------------------------------|
| `GET /models`           | Lists all models (cached + loaded) with status                      |
| `POST /models/load`     | Explicitly load a model by ID                                       |
| `POST /models/unload`   | Unload a model to reclaim VRAM                                      |

Default model-to-endpoint routing:

| `"model"` field in request                    | Routes to         | Supported endpoints                        |
|-----------------------------------------------|-------------------|--------------------------------------------|
| `ggml-org/gemma-4-E2B-it-GGUF:Q4_K_M`        | Gemma 4 E2B       | Chat, completions, multimodal, tool calling |
| `nomic-ai/nomic-embed-text-v1.5-GGUF`         | Embed model       | `/v1/embeddings`                           |
| `gpustack/bge-reranker-v2-m3-GGUF`            | Reranker          | `/v1/rerank`                               |

To change these, edit `config/models.ini`.

## JSON schema + thinking mode interaction

> [!analysis]
> When `LLAMA_ARG_REASONING=auto` is active (the default in this stack), Gemma 4 E2B
> enters thinking mode on complex requests. Thinking tokens go into `reasoning_content`
> and count against `max_tokens`. With constrained JSON output, the model exhausts
> the token budget in the thinking phase and returns empty `content` with
> `finish_reason: "length"`.
>
> **Fix**: add `"chat_template_kwargs": {"enable_thinking": false}` to any request that
> uses `response_format` / `json_schema`. Thinking adds no value when the output grammar
> already fully constrains the response.

```json
{
  "model": "gemma4",
  "response_format": {"type": "json_schema", "json_schema": { ... }},
  "chat_template_kwargs": {"enable_thinking": false},
  "max_tokens": 64
}
```

## Function calling details

- Requires `--jinja` flag (set via `LLAMA_ARG_JINJA=true` — enabled in both env files)
- Gemma 4's built-in `gemma` Jinja template supports function/tool calling natively
- Per-request: add `"tools": [...]` and `"tool_choice": "auto"` to the chat request
- For single tool calls: set `"parallel_tool_calls": false`
- Function call response arrives in `choices[0].message.tool_calls`

### WebUI built-in tools

The server exposes built-in filesystem/shell tools (`--tools all`). These are
**disabled by default** in this stack. They expose local file read/write and shell
execution to the model — only enable in air-gapped, single-user, or explicitly
trusted environments.

To enable: uncomment `LLAMA_ARG_TOOLS=all` in `env/gemma4-e2b.cuda.env`.

## Multimodal image input

Send images via the OAI chat completions endpoint content parts:

```json
{
  "messages": [{
    "role": "user",
    "content": [
      { "type": "image_url", "image_url": { "url": "https://..." } },
      { "type": "text", "text": "Describe this image." }
    ]
  }]
}
```

Both remote URLs and base64-encoded inline images are supported:

```json
{ "type": "image_url", "image_url": { "url": "data:image/jpeg;base64,/9j/..." } }
```

**Best practice**: place image content *before* the text prompt for optimal Gemma 4
performance.

### Variable image resolution

Gemma 4 supports configurable visual token budgets (70, 140, 280, 560, 1120 tokens per
image). Higher budgets preserve more detail; lower budgets are faster:

```
LLAMA_ARG_IMAGE_MAX_TOKENS=560    # fine detail (OCR, documents)
LLAMA_ARG_IMAGE_MAX_TOKENS=140    # classification/captioning
```

## Multimodal audio input (experimental)

Audio input goes via the same chat content parts mechanism. Refer to llama.cpp
multimodal docs for the exact content part format. Quality is model/content dependent.
If audio modality is unavailable at runtime, requests will return an error — document
this as a runtime compatibility note, not a stack configuration bug.

## Embeddings (router mode)

The embedding model (`nomic-ai/nomic-embed-text-v1.5-GGUF`) uses mean pooling.
**nomic-embed-text requires a task prefix on the input**:

| Task type      | Prefix to prepend          |
|----------------|----------------------------|
| Search query   | `search_query: `           |
| Search passage | `search_document: `        |
| Classification | `classification: `         |
| General        | `clustering: `             |

Example:
```json
{ "input": ["search_query: How does RLHF work?"] }
```

## Reranking (router mode)

Use `/v1/rerank` with the reranker model ID. The endpoint scores each document against
the query and returns ranked indices:

```json
{
  "model": "gpustack/bge-reranker-v2-m3-GGUF",
  "query": "your query",
  "documents": ["doc 1", "doc 2", "doc 3"],
  "top_n": 2
}
```

## TLS

TLS is opt-in via llama.cpp's native certificate support. Set in the relevant env file:

```
LLAMA_ARG_SSL_CERT_FILE=/certs/server.crt
LLAMA_ARG_SSL_KEY_FILE=/certs/server.key
```

See `certs/README.md` for certificate placement and self-signed cert generation.

For internet-facing production use, prefer a reverse proxy for TLS termination.

## API key authentication

`LLAMA_API_KEY` is read from `.env`. All endpoints (except `GET /health`) require:

```
Authorization: Bearer <your-key>
```

To supply multiple keys: `LLAMA_API_KEY=key1,key2,key3`

## Observability endpoints

| Endpoint       | Default state    | Controlled by                        |
|----------------|------------------|--------------------------------------|
| `GET /metrics` | Disabled         | `LLAMA_ARG_ENDPOINT_METRICS=true`    |
| `GET /slots`   | Enabled          | Set `LLAMA_ARG_NO_ENDPOINT_SLOTS=1` to disable |
| `GET /props`   | Always enabled   | Not configurable                     |

These endpoints are authentication-protected but should be restricted at the network
level when deployed beyond localhost.

## See also

- [[01-model-mapping]] — model identity and modality support
- [[00-overview]] — router mode architecture diagram
- [[03-operations]] — how to start each profile, TLS setup, key rotation
- [[04-verification]] — curl commands for every endpoint listed here
- [[vllm-comparison]] — llama.cpp vs vLLM backend comparison, structured outputs differences
- [[index]] — full wiki catalog
