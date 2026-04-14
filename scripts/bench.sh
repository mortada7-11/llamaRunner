#!/usr/bin/env bash
# bench.sh — measure prompt-processing and token-generation throughput
#
# Uses the /completion endpoint's built-in timing data.
# The server must already be running and the model must be loaded.
#
# Usage:
#   bash scripts/bench.sh
#   BASE=http://my-host:8080 PROMPT_LEN=512 N_GEN=256 RUNS=3 bash scripts/bench.sh
#
# Outputs: PP (prompt processing) and TG (token generation) tokens/second.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$ROOT_DIR/.env"

BASE="${BASE:-http://localhost:8080}"
PROMPT_LEN="${PROMPT_LEN:-256}"   # approximate number of prompt tokens
N_GEN="${N_GEN:-128}"             # tokens to generate
RUNS="${RUNS:-3}"                  # number of runs to average

if [[ -z "${API_KEY:-}" && -f "$ENV_FILE" ]]; then
  API_KEY=$(grep -E '^LLAMA_API_KEY=' "$ENV_FILE" | cut -d= -f2- | tr -d '"' | tr -d "'")
fi

if [[ -z "${API_KEY:-}" || "$API_KEY" == "change-me" ]]; then
  echo "ERROR: API_KEY is not set. Export API_KEY or set LLAMA_API_KEY in .env"
  exit 1
fi

AUTH="Authorization: Bearer $API_KEY"
CT="Content-Type: application/json"

# Build a dummy prompt of approximately PROMPT_LEN tokens (1 token ≈ 1 word here)
PROMPT=$(python3 -c "print('benchmark ' * int('$PROMPT_LEN'))" 2>/dev/null \
         || printf '%0.s benchmark' $(seq 1 "$PROMPT_LEN"))

echo "=== llamaRunner bench ==="
echo "Target     : $BASE"
echo "Prompt len : ~$PROMPT_LEN tokens"
echo "Gen tokens : $N_GEN"
echo "Runs       : $RUNS"
echo ""

pp_sum=0
tg_sum=0
ok=0

for i in $(seq 1 "$RUNS"); do
  response=$(curl -sS \
    -H "$AUTH" -H "$CT" \
    "$BASE/completion" \
    -d "{\"prompt\": \"$PROMPT\", \"n_predict\": $N_GEN, \"temperature\": 0, \"cache_prompt\": false}" \
    2>&1)

  pp=$(echo "$response" | python3 -c \
    "import sys,json; d=json.load(sys.stdin); print(f\"{d['timings']['prompt_per_second']:.2f}\")" \
    2>/dev/null)
  tg=$(echo "$response" | python3 -c \
    "import sys,json; d=json.load(sys.stdin); print(f\"{d['timings']['predicted_per_second']:.2f}\")" \
    2>/dev/null)

  if [[ -z "$pp" || -z "$tg" ]]; then
    echo "  Run $i: FAILED — $(echo "$response" | head -1)"
    continue
  fi

  echo "  Run $i: PP=$pp tok/s  TG=$tg tok/s"
  pp_sum=$(python3 -c "print($pp_sum + $pp)" 2>/dev/null || echo 0)
  tg_sum=$(python3 -c "print($tg_sum + $tg)" 2>/dev/null || echo 0)
  ok=$(( ok + 1 ))
done

echo ""

if [[ $ok -gt 0 ]]; then
  pp_avg=$(python3 -c "print(f'{$pp_sum / $ok:.2f}')" 2>/dev/null || echo "N/A")
  tg_avg=$(python3 -c "print(f'{$tg_sum / $ok:.2f}')" 2>/dev/null || echo "N/A")
  echo "Average PP : $pp_avg tok/s  (prompt processing)"
  echo "Average TG : $tg_avg tok/s  (token generation)"
else
  echo "All runs failed. Is the server running and the model loaded?"
  exit 1
fi

echo ""
echo "GPU memory usage (run on host):"
echo "  nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader"
