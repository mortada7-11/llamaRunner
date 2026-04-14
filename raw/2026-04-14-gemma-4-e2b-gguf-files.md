# Source: ggml-org/gemma-4-E2B-it-GGUF — File listing

**URL**: https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/tree/main  
**Retrieved**: 2026-04-14  
**Repo total size**: 15.8 GB

## Files in main branch

| Filename | Size | Notes |
|---|---|---|
| `gemma-4-E2B-it-Q8_0.gguf` | 4.97 GB | Main model weights — Q8_0 quantization |
| `gemma-4-E2B-it-bf16.gguf` | 9.31 GB | Main model weights — BF16 (reference) |
| `mmproj-gemma-4-E2B-it-Q8_0.gguf` | 557 MB | Multimodal projector (vision+audio) for Q8_0 |
| `mmproj-gemma-4-E2B-it-bf16.gguf` | 987 MB | Multimodal projector (vision+audio) for BF16 |
| `README.md` | 194 B | One-liner: `llama-server -hf ggml-org/gemma-4-E2B-it-GGUF` |
| `.gitattributes` | 2.09 kB | LFS tracking rules |

## Key takeaways

- **Q4_K_M does NOT exist** — this caused `HEAD failed, status: 404` on first run because
  llama.cpp defaults to Q4_K_M when no file is specified.
- Only two quantization levels are published: Q8_0 and bf16.
- Each has a matching mmproj for multimodal (vision + audio) support.
- llama.cpp auto-selects the matching mmproj when loading via `--hf-repo`.
- Fix: set `LLAMA_ARG_HF_FILE=gemma-4-E2B-it-Q8_0.gguf` explicitly.

## Commit history note

An earlier commit (`a1dac71`) deleted `gemma-4-e2b-it-Q8_0.gguf` (all lowercase).
The current file is `gemma-4-E2B-it-Q8_0.gguf` (mixed case). Case matters on Linux.
