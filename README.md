# llamaRunner

Run **Gemma 4 E2B** (`gemma4:e2b`) via [llama.cpp](https://github.com/ggml-org/llama.cpp)
in Docker on NVIDIA GPU, with the full OpenAI-compatible API surface, multimodal input
(image + audio), function calling, structured output, embeddings, and reranking.

---

## Prerequisites

- Linux host, Docker Engine 24+, Docker Compose V2
- NVIDIA GPU, NVIDIA drivers 525+, [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)
- 8 GB+ VRAM recommended (Q4\_K\_M weights + 32K context + 2 parallel slots ≈ ~7 GB)

Verify GPU access works in Docker before proceeding:

```bash
docker run --rm --gpus all nvidia/cuda:12.0-base-ubuntu20.04 nvidia-smi
```

---

## Quick start

```bash
# 1. Configure
cp .env.example .env
#    Edit .env — set LLAMA_API_KEY to a strong secret value

# 2. Start (downloads ~7.2 GB model on first run)
docker compose --profile server up -d
docker compose --profile server logs -f llama-server
#    Wait for: "all slots are idle"

# 3. Verify
export API_KEY=<your-key>
curl -fs http://localhost:8080/health                # {"status":"ok"}
bash scripts/smoke-test.sh                          # run all endpoint tests
```

---

## Operating modes

| Command                                    | Mode                                         |
|--------------------------------------------|----------------------------------------------|
| `docker compose --profile server up -d`    | Single model: Gemma 4 E2B on port 8080       |
| `docker compose --profile router up -d`    | Router: Gemma 4 + embed model + reranker     |

Only one mode should run at a time (both bind the same host port).

---

## Capability matrix

| Capability                        | Single-model | Router          |
|-----------------------------------|--------------|-----------------|
| Chat completions (OAI)            | ✅           | ✅              |
| Responses API (OAI)               | ✅           | ✅              |
| Anthropic Messages API            | ✅           | ✅              |
| Streaming                         | ✅           | ✅              |
| Image input (multimodal)          | ✅           | ✅              |
| Audio input (experimental)        | ✅           | ✅              |
| Function calling / tool use       | ✅           | ✅              |
| JSON schema constrained output    | ✅           | ✅              |
| Thinking / reasoning              | ✅           | ✅              |
| FIM / code infill                 | ✅           | ✅              |
| Prometheus metrics                | ✅           | ✅              |
| Embeddings                        | ⚠️ not recommended | ✅ dedicated model |
| Reranking                         | ❌           | ✅ dedicated model |
| Model load / unload API           | ❌           | ✅              |
| TLS (native)                      | ✅ opt-in    | ✅ opt-in       |

---

## Configuration files

| File                         | Purpose                                              |
|------------------------------|------------------------------------------------------|
| `.env`                       | Image tag, host port, API key, HF token              |
| `env/gemma4-e2b.cuda.env`    | Gemma 4 E2B server flags (context, GPU, multimodal)  |
| `env/router.env`             | Router mode flags                                    |
| `config/models.ini`          | Per-model presets for router mode                    |

---

## Model

`gemma4:e2b` maps to `ggml-org/gemma-4-E2B-it-GGUF` on Hugging Face.
Downloaded automatically to a named Docker volume on first start.

See [wiki/01-model-mapping.md](wiki/01-model-mapping.md) for quantization options,
VRAM estimates, context window guidance, and thinking mode usage.

---

## Scripts

```bash
# Run all endpoint smoke tests
bash scripts/smoke-test.sh

# Measure throughput (PP and TG tokens/sec)
bash scripts/bench.sh
```

---

## Wiki

Full operational notes in `wiki/`:

| File | Contents |
|------|----------|
| [wiki/00-overview.md](wiki/00-overview.md) | Architecture, host requirements, directory map |
| [wiki/01-model-mapping.md](wiki/01-model-mapping.md) | Model identity, modalities, VRAM, quantizations |
| [wiki/02-capabilities.md](wiki/02-capabilities.md) | Endpoint-by-endpoint support matrix |
| [wiki/03-operations.md](wiki/03-operations.md) | Startup, upgrades, model download, TLS, GPU tuning |
| [wiki/04-verification.md](wiki/04-verification.md) | Copy-paste curl commands for every endpoint |

---

## Security notes

- `LLAMA_API_KEY` is enforced on all endpoints except `GET /health`
- Metrics and slot endpoints are enabled by default — restrict network access if
  deploying beyond localhost
- WebUI built-in tools (`--tools all`) are disabled; only enable in air-gapped or
  explicitly trusted environments
- TLS is opt-in; see [certs/README.md](certs/README.md)
