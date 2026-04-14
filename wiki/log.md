---
title: "Operation Log"
tags: [log]
date: 2026-04-13
---

# Operation Log

Append-only chronological record of wiki operations.
Each entry starts with `## [YYYY-MM-DD] <operation> | <title>` for easy grepping.

Quick grep for last 5 entries:
```bash
grep "^## \[" wiki/log.md | tail -5
```

---

## [2026-04-13] create | Initial wiki build — llamaRunner project

Created the initial wiki for the llamaRunner project covering Gemma 4 E2B on llama.cpp in Docker.

Sources consulted:
- llama.cpp GitHub README and server documentation (fetched live)
- `ggml-org/gemma-4-E2B-it-GGUF` model card on HuggingFace
- `ollama.com/library/gemma4:e2b` model page (confirmed GGUF mapping and modalities)
- Docker Compose and NVIDIA Container Toolkit documentation

Pages created: [[00-overview]], [[01-model-mapping]], [[02-capabilities]], [[03-operations]], [[04-verification]]
Infrastructure created: `docker-compose.yml`, `env/gemma4-e2b.cuda.env`, `env/router.env`, `config/models.ini`, `scripts/smoke-test.sh`, `scripts/bench.sh`

## [2026-04-13] create | Karpathy Wiki Method infrastructure applied

Added missing structural elements required by the LLM Wiki pattern:

- `CLAUDE.md` — schema file (ingestion/query/lint workflows, log format, claim confidence callouts)
- `wiki/index.md` — content catalog with one-line summaries per page, organized by category
- `wiki/log.md` — this file; append-only operation log
- `raw/README.md` — documents the immutable sources layer
- YAML frontmatter added to all 5 wiki pages (title, tags, date, sources, status)
- `## See also` cross-reference sections added to all wiki pages with `[[wikilink]]` syntax
- `.gitignore` updated to never ignore `raw/` (raw sources must be committed as source of truth)

## [2026-04-14] ingest | gemma-4-E2B-it-GGUF file listing (HuggingFace)

Ingested `raw/2026-04-14-gemma-4-e2b-gguf-files.md` — the actual file listing from
`ggml-org/gemma-4-E2B-it-GGUF`. This corrected a critical stale claim: the repo contains
**only Q8_0 and bf16** (no Q4_K_M, Q6_K, or F16). The default Q4_K_M probe was returning
404 and preventing the model from loading on first run.

Pages updated: [[01-model-mapping]] (quant table, VRAM table, sources: 2→3, date bumped).
Files fixed: `env/gemma4-e2b.cuda.env` (added explicit `LLAMA_ARG_HF_FILE=gemma-4-E2B-it-Q8_0.gguf`),
`config/models.ini` (section key updated from `:Q4_K_M` to `:Q8_0`).

## [2026-04-14] update | smoke-test.sh: CRLF key extraction + schema grep pattern

Two bugs in smoke-test.sh diagnosed and fixed:

**Bug A — CRLF in .env**: Windows line endings (`\r\n`) caused the API key to be extracted
with a trailing `\r`. llama.cpp server returned HTTP 400 on all authenticated endpoints.
Fix: added `| tr -d $'\r'` to the key extraction pipeline.

**Bug B — Escaped JSON pattern**: JSON schema test checked for `"name"` in the response,
but the structured output is a JSON string inside a JSON string, so keys arrive as `\"name\"`.
Fix: changed the grep pattern to `Alice` (an unescaped alphanumeric value in the response).

Final state: 12 passed / 0 failed / 1 skipped (multimodal image — mmproj downloading).

## [2026-04-14] update | JSON schema + thinking mode incompatibility

Diagnosed smoke test failure: `LLAMA_ARG_REASONING=auto` causes thinking tokens to
consume the entire `max_tokens` budget before any constrained JSON is produced.
`content` is empty, `finish_reason: "length"`.

Fixes applied:
- `scripts/smoke-test.sh`: added `"chat_template_kwargs":{"enable_thinking":false}` to SCHEMA_PAYLOAD
- `wiki/02-capabilities.md`: new section "JSON schema + thinking mode interaction" with `[!analysis]` callout and example fix

## [2026-04-14] create | vLLM backend comparison page

Created [[vllm-comparison]] comparing llama.cpp (current backend) with vLLM as an alternative.

Sources consulted:
- vLLM structured outputs documentation (docs.vllm.ai, v0.19.0) — fetched live 2026-04-14
- vLLM supported models list (docs.vllm.ai, v0.19.0) — fetched live 2026-04-14

Page covers: Gemma 4 support matrix in both backends, model weight formats (GGUF vs HF safetensors),
structured outputs backends (xgrammar/guidance/outlines/lm-format-enforcer vs GBNF grammar),
throughput/batching tradeoffs (PagedAttention), API compatibility differences, and migration steps.

Updated: [[index]] (added [[vllm-comparison]] row under Capabilities & API, added quick nav entry),
[[02-capabilities]] See also (added [[vllm-comparison]] link).
