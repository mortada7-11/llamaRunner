# models directory
# Place local GGUF files here to override the HuggingFace auto-download path.
# Mounted read-only at /models inside the container.
#
# Example: to use a local quantized file instead of downloading from HF,
# place it here and set in env/gemma4-e2b.cuda.env:
#   LLAMA_ARG_MODEL=/models/gemma-4-E2B-it-Q8_0.gguf
#   (and remove LLAMA_ARG_HF_REPO)
#
# Model files (*.gguf, *.bin) are gitignored — see .gitignore.
