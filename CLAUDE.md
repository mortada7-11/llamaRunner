# LlamaRunner Wiki — Schema

This document tells the LLM agent how the wiki is structured and what workflows to follow.
Copy it into every new session before touching the wiki.

**You are the wiki maintainer. You write and update the wiki. The human reads it.**

---

## Directory layout

```
llamaRunner/
├── raw/            # Immutable source documents — never modify
├── wiki/           # LLM-maintained markdown pages — you own this
│   ├── index.md    # Content catalog — update on every ingest or page change
│   ├── log.md      # Append-only operation log
│   └── *.md        # Entity, concept, and runbook pages
├── CLAUDE.md       # This file — the schema (also works as AGENTS.md for Codex)
└── ...             # Project files (docker-compose.yml, scripts/, env/, etc.)
```

---

## Source layers

| Layer | Path | Who owns it | Rule |
|-------|------|-------------|------|
| Raw sources | `raw/` | Human curates, LLM reads | **Never modify**. Source of truth. |
| Wiki | `wiki/` | LLM writes, human reads | You create, update, cross-reference. |
| Schema | `CLAUDE.md` | Co-evolved | Update when conventions change. |

**What belongs in `raw/`**: llama.cpp server README, model cards, HuggingFace model pages,
benchmark results, upstream release notes, saved web pages, Docker docs excerpts.
Filename convention: `YYYY-MM-DD-short-slug.md` (e.g. `2026-04-13-llama-cpp-server-readme.md`).

---

## Wiki page conventions

### Naming
- Use kebab-case filenames: `gemma-4-e2b.md`, `flash-attention.md`, `router-mode.md`
- **Entity pages**: one page per named thing (model, tool, flag, vendor)
- **Concept pages**: one page per technique or capability
- **Runbook pages**: step-by-step operational procedures
- **Source pages**: summary + key takeaways from a single raw source
- Legacy numbered pages (`00-overview.md` etc.) are grandfathered; prefer the naming above for new pages

### Frontmatter (required on every wiki page)

```yaml
---
title: "Human-readable title"
tags: [entity|concept|runbook|source, <domain-tags>]
date: YYYY-MM-DD        # date last substantively updated
sources: N              # number of raw sources this page synthesizes from
status: seedling | developing | mature
---
```

### Cross-references
- Use `[[page-name]]` wikilinks (Obsidian-compatible). Strip the `.md` extension.
- Every page **must** have at least one inbound link (from another page or from `index.md`).
- Orphan pages (zero inbound links) are a lint error.
- Add a `## See also` section at the bottom of every entity/concept page listing related pages.

### Claim confidence
When inserting claims, mark their epistemic status using Obsidian callouts:

```
> [!source] Source: llama.cpp server README, 2026-04-11
> Verbatim quote or close paraphrase from a raw source.

> [!analysis]
> Your inference from sourced facts. Show the reasoning chain.

> [!unverified]
> No authoritative source yet. Flag for future verification.

> [!gap]
> Explicitly missing information. **Do not fill with a plausible guess.**
```

---

## Operations

### Ingest

When the human provides a new source document:

1. Read the source and discuss key takeaways.
2. Save a copy to `raw/` (`YYYY-MM-DD-slug.md`).
3. Write a summary/source page in `wiki/` — or update an existing page if one already exists.
4. Update or create **entity and concept pages** that the source touches (a single source can touch 5–15 pages).
5. Update `wiki/index.md` — add or revise all affected entries.
6. Append one entry to `wiki/log.md` using the format below.

### Query

When the human asks a question:

1. Read `wiki/index.md` first — find the relevant pages.
2. Read those pages in full.
3. Synthesize an answer with inline citations (`[[page-name]]` or `raw/filename.md`).
4. If the answer is a valuable new synthesis, offer to file it as a new wiki page.
5. If filed, append a `query` entry to `wiki/log.md`.

### Lint

Periodically (or on request), health-check the wiki:

- Contradictions between pages
- Stale claims superseded by newer sources
- Orphan pages (no inbound links)
- Concepts mentioned in multiple pages but lacking their own page
- Missing bidirectional cross-references
- Frontmatter fields that are empty, wrong type, or missing `status`
- `log.md` entries without corresponding wiki updates

Report lint findings as a numbered list. Fix only after human approval.

---

## Log format

Every entry in `wiki/log.md` must start with:

```
## [YYYY-MM-DD] <operation> | <title>
```

`<operation>` is one of: `ingest`, `query`, `lint`, `create`, `update`, `refactor`

Then a short paragraph (2–5 lines) describing what changed and why.

Quick grep to see last 5 entries:
```bash
grep "^## \[" wiki/log.md | tail -5
```

---

## Conventions for this domain

This wiki covers **running Gemma 4 E2B (and supporting models) via llama.cpp in Docker**.
Key entities: `gemma-4-e2b`, models in `config/models.ini`, llama.cpp server, Docker Compose profiles.
Key concepts: KV cache quantization, flash attention, router mode, mmproj (vision), embeddings, reranking.

When ingesting new llama.cpp release notes, always update:
- `wiki/04-verification.md` — new or changed endpoints
- `wiki/02-capabilities.md` — new capabilities
- `wiki/03-operations.md` — changed flags or operational procedures
- `wiki/index.md` — bump `sources` count on affected pages
- `wiki/log.md` — one `ingest` entry
