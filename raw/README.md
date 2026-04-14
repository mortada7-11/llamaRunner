# Raw Sources

This directory holds **immutable** source documents.

## Rules

- **Never edit files here.** They are the source of truth.
- The LLM reads from `raw/` to build and update `wiki/`. It never writes here.
- The human curates `raw/` — you decide what sources to add and when.
- **Commit raw sources to git.** They must not be gitignored.

## File naming convention

```
YYYY-MM-DD-short-slug.md
```

Examples:
- `2026-04-13-llama-cpp-server-readme.md`
- `2026-04-13-gemma-4-e2b-model-card.md`
- `2026-04-13-ollama-gemma4-e2b-page.md`
- `2026-04-13-nvidia-container-toolkit-install.md`

## What belongs here

- llama.cpp server README and changelogs
- HuggingFace model cards for Gemma 4 E2B, nomic-embed, bge-reranker
- NVIDIA Container Toolkit installation docs
- Docker Compose V2 release notes
- Benchmark results and performance measurements
- Any web article, paper, or doc that informed a wiki page

## What does NOT belong here

- Your own notes or analysis (those go in `wiki/`)
- Config files, scripts, or generated artifacts
- Secrets or credentials

## How to add a source

1. Save the document here with the naming convention above.
2. Tell the LLM: "Ingest `raw/YYYY-MM-DD-slug.md`."
3. The LLM will update the relevant wiki pages and `wiki/log.md`.

See `CLAUDE.md` § Ingest workflow for the full procedure.
