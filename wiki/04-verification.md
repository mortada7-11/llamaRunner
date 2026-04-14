---
title: "Verification Commands"
tags: [runbook, testing]
date: 2026-04-13
sources: 1
status: developing
---

# 04 — Verification

Copy-paste commands to verify every supported endpoint.

## Setup

```bash
# Run once per terminal session
export BASE=http://localhost:8080
export API_KEY=$(grep LLAMA_API_KEY .env | cut -d= -f2)
```

Or use the automated smoke test:

```bash
bash scripts/smoke-test.sh
```

---

## Health

```bash
curl -fs $BASE/health | jq .
# Expected: { "status": "ok" }
```

> Health is public — no API key required.

---

## Models list

```bash
curl -fs $BASE/v1/models \
  -H "Authorization: Bearer $API_KEY" | jq '.data[].id'
```

---

## Chat completion (text)

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [{"role": "user", "content": "Reply with exactly the word OK."}],
    "temperature": 1,
    "top_k": 64,
    "top_p": 0.95,
    "max_tokens": 8
  }' | jq '.choices[0].message.content'
```

---

## Chat completion (streaming)

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [{"role": "user", "content": "Count to 5."}],
    "stream": true,
    "max_tokens": 64
  }'
# Expected: stream of data: {...} Server-Sent Events
```

---

## Responses API (OAI)

```bash
curl -fs $BASE/v1/responses \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "input": "What is 2 + 2?",
    "max_output_tokens": 32
  }' | jq '.output_text'
```

---

## Anthropic Messages API

```bash
curl -fs $BASE/v1/messages \
  -H "Content-Type: application/json" \
  -H "x-api-key: $API_KEY" \
  -d '{
    "model": "gemma4",
    "messages": [{"role": "user", "content": "Say hello."}],
    "max_tokens": 32
  }' | jq '.content[0].text'
```

---

## Thinking mode

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [
      {"role": "system", "content": "<|think|>You are a careful reasoning assistant."},
      {"role": "user", "content": "Is 17 a prime number? Think step by step."}
    ],
    "max_tokens": 256
  }' | jq '.choices[0].message'
# reasoning_content contains the thought block; content contains the final answer
```

---

## Function calling / tool use

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [{"role": "user", "content": "What is the weather in Paris?"}],
    "tools": [{
      "type": "function",
      "function": {
        "name": "get_weather",
        "description": "Get the current weather for a city",
        "parameters": {
          "type": "object",
          "properties": {
            "city": {"type": "string", "description": "The city name"}
          },
          "required": ["city"]
        }
      }
    }],
    "tool_choice": "auto",
    "max_tokens": 128
  }' | jq '.choices[0].message.tool_calls'
```

---

## JSON schema constrained output

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [{"role": "user", "content": "Give me a person with name Alice and age 30."}],
    "response_format": {
      "type": "json_schema",
      "json_schema": {
        "name": "person",
        "schema": {
          "type": "object",
          "properties": {
            "name": {"type": "string"},
            "age":  {"type": "integer"}
          },
          "required": ["name", "age"]
        }
      }
    },
    "max_tokens": 64
  }' | jq '.choices[0].message.content | fromjson'
```

---

## Multimodal — image input

```bash
curl -fs $BASE/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4",
    "messages": [{
      "role": "user",
      "content": [
        {
          "type": "image_url",
          "image_url": {
            "url": "https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/PNG_transparency_demonstration_1.png/280px-PNG_transparency_demonstration_1.png"
          }
        },
        {"type": "text", "text": "What do you see in this image? One sentence."}
      ]
    }],
    "max_tokens": 128
  }' | jq '.choices[0].message.content'
```

> If the mmproj has not yet been downloaded, the first multimodal request will be slow
> while llama.cpp fetches the projector file.

---

## Fill-in-the-middle (FIM / code infill)

```bash
curl -fs $BASE/infill \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "input_prefix": "def add(a, b):\n    ",
    "input_suffix": "\n    return result",
    "max_tokens": 32
  }' | jq '.content'
```

---

## Tokenize

```bash
curl -fs $BASE/tokenize \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"content": "Hello world", "add_special": true, "with_pieces": true}' | jq '.tokens'
```

---

## Metrics

```bash
curl -fs $BASE/metrics \
  -H "Authorization: Bearer $API_KEY" | grep llamacpp
```

---

## Slots

```bash
curl -fs $BASE/slots \
  -H "Authorization: Bearer $API_KEY" | jq '[.[] | {id, is_processing, n_ctx}]'
```

---

## Server props

```bash
curl -fs $BASE/props \
  -H "Authorization: Bearer $API_KEY" | jq '{total_slots, model_path, modalities}'
```

---

## Embeddings (router mode — requires embed model loaded)

```bash
# nomic-embed-text requires a task prefix
curl -fs $BASE/v1/embeddings \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "nomic-ai/nomic-embed-text-v1.5-GGUF",
    "input": [
      "search_query: What is llama.cpp?",
      "search_document: llama.cpp is a C++ inference engine for LLMs."
    ],
    "encoding_format": "float"
  }' | jq '.data[0].embedding | length'
# Expected: embedding vector dimension (e.g. 768)
```

---

## Reranking (router mode — requires reranker model loaded)

```bash
curl -fs $BASE/v1/rerank \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpustack/bge-reranker-v2-m3-GGUF",
    "query": "What is a panda?",
    "documents": [
      "A panda is a bear species native to China.",
      "Paris is the capital of France.",
      "Giant pandas eat bamboo for most of the day."
    ],
    "top_n": 2
  }' | jq '.results'
# Expected: top 2 ranked results with document indices and relevance scores
```

---

## Router model management (router mode only)

```bash
# List all models
curl -fs $BASE/models \
  -H "Authorization: Bearer $API_KEY" | jq '.data[] | {id: .id, status: .status.value}'

# Load embed model
curl -fs $BASE/models/load \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "nomic-ai/nomic-embed-text-v1.5-GGUF"}'

# Unload Gemma
curl -fs $BASE/models/unload \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "ggml-org/gemma-4-E2B-it-GGUF:Q4_K_M"}'

## See also

- [[02-capabilities]] — explains what each endpoint does and when it is available
- [[03-operations]] — how to start the stack before running these commands
- [[00-overview]] — architecture context for single-model vs router
- [[01-model-mapping]] — model identity for requests that require specifying a model name
- [[index]] — full wiki catalog
```
