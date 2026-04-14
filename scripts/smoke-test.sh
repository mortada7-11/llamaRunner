#!/usr/bin/env bash
# smoke-test.sh — verify all enabled endpoints against the running stack
#
# Usage:
#   bash scripts/smoke-test.sh
#   BASE=http://my-host:8080 bash scripts/smoke-test.sh
#
# Reads LLAMA_API_KEY from .env if API_KEY is not already exported.
# Requires: curl, jq (optional — used only for formatting, not for pass/fail logic)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$ROOT_DIR/.env"

BASE="${BASE:-http://localhost:8080}"

# Load API key from .env if not already set
if [[ -z "${API_KEY:-}" && -f "$ENV_FILE" ]]; then
  API_KEY=$(grep -E '^LLAMA_API_KEY=' "$ENV_FILE" | cut -d= -f2- | tr -d '"' | tr -d "'" | tr -d $'\r')
fi

if [[ -z "${API_KEY:-}" || "$API_KEY" == "change-me" ]]; then
  echo "ERROR: API_KEY is not set or is still 'change-me'."
  echo "       Export API_KEY or set LLAMA_API_KEY in .env"
  exit 1
fi

AUTH="Authorization: Bearer $API_KEY"
CT="Content-Type: application/json"
pass=0
fail=0
skip=0

# ── Helpers ──────────────────────────────────────────────────────────────────

_pass() { echo "  PASS  $1"; pass=$(( pass + 1 )); }
_fail() { echo "  FAIL  $1"; [[ -n "${2:-}" ]] && echo "        $2"; fail=$(( fail + 1 )); }
_skip() { echo "  SKIP  $1"; skip=$(( skip + 1 )); }

# Run curl; store response in $r, HTTP status in $http_status.
# Returns 0 on 2xx responses, non-zero otherwise. Never exits the script.
_curl() {
  local url="$1"; shift
  r=$(curl -sS -w '\n%{http_code}' "$url" "$@" 2>&1)
  http_status=$(echo "$r" | tail -1)
  r=$(echo "$r" | head -n -1)
  [[ "$http_status" =~ ^2 ]]
}

_check() {
  local name="$1" pattern="$2"
  if echo "$r" | grep -qE "$pattern"; then
    _pass "$name"
  else
    _fail "$name" "pattern not found: $pattern | response: $(echo "$r" | head -1)"
  fi
}

# ── Tests ────────────────────────────────────────────────────────────────────

echo "=== llamaRunner smoke test ==="
echo "Target : $BASE"
echo "Date   : $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
echo ""

# 1. Health (public — no auth)
echo "--- Health ---"
if _curl "$BASE/health"; then
  _check "GET /health (no auth)" '"ok"'
else
  _fail "GET /health (no auth)" "HTTP $http_status — is the server running?"
fi

# 2. Models list
echo "--- Models ---"
if _curl "$BASE/v1/models" -H "$AUTH"; then
  _check "GET /v1/models" '"object"'
else
  _fail "GET /v1/models" "HTTP $http_status"
fi

# 3. Chat completions
echo "--- Chat completions ---"
CHAT_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":"Reply with exactly the single word PASS and nothing else."}],"temperature":0,"max_tokens":8}'
if _curl "$BASE/v1/chat/completions" -H "$AUTH" -H "$CT" -d "$CHAT_PAYLOAD"; then
  _check "POST /v1/chat/completions" '"content"'
else
  _fail "POST /v1/chat/completions" "HTTP $http_status"
fi

# 4. Streaming
echo "--- Streaming ---"
STREAM_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":"Say hi."}],"stream":true,"max_tokens":16}'
if _curl "$BASE/v1/chat/completions" -H "$AUTH" -H "$CT" -d "$STREAM_PAYLOAD"; then
  _check "POST /v1/chat/completions (stream)" 'data:'
else
  _fail "POST /v1/chat/completions (stream)" "HTTP $http_status"
fi

# 5. Responses API
echo "--- Responses API ---"
RESP_PAYLOAD='{"model":"gemma4","input":"Reply with the number 1.","max_output_tokens":16}'
if _curl "$BASE/v1/responses" -H "$AUTH" -H "$CT" -d "$RESP_PAYLOAD"; then
  _check "POST /v1/responses" '"output"'
else
  _fail "POST /v1/responses" "HTTP $http_status"
fi

# 6. Anthropic Messages API
echo "--- Anthropic Messages API ---"
ANTHRO_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":"Say hello."}],"max_tokens":32}'
if _curl "$BASE/v1/messages" -H "Content-Type: application/json" -H "x-api-key: $API_KEY" -d "$ANTHRO_PAYLOAD"; then
  _check "POST /v1/messages" '"content"'
else
  _fail "POST /v1/messages" "HTTP $http_status"
fi

# 7. Function calling / tool use
echo "--- Function calling ---"
TOOL_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":"What is the weather in London?"}],"tools":[{"type":"function","function":{"name":"get_weather","description":"Get weather for a city","parameters":{"type":"object","properties":{"city":{"type":"string"}},"required":["city"]}}}],"tool_choice":"auto","max_tokens":128}'
if _curl "$BASE/v1/chat/completions" -H "$AUTH" -H "$CT" -d "$TOOL_PAYLOAD"; then
  # Accept either a tool_call response or a regular content response
  if echo "$r" | grep -qE 'tool_calls|get_weather|function'; then
    _pass "POST /v1/chat/completions (tool use)"
  else
    _fail "POST /v1/chat/completions (tool use)" "no tool_calls/function in response"
  fi
else
  _fail "POST /v1/chat/completions (tool use)" "HTTP $http_status"
fi

# 8. JSON schema constrained output
echo "--- Structured output ---"
# thinking=false: thinking mode consumes the token budget before producing structured JSON.
# With thinking enabled, content is empty and finish_reason is "length" even at max_tokens=64.
# Disable thinking for schema-constrained requests; the grammar already fully constrains output.
SCHEMA_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":"Give me a person with name Alice and age 30."}],"response_format":{"type":"json_schema","json_schema":{"name":"person","schema":{"type":"object","properties":{"name":{"type":"string"},"age":{"type":"integer"}},"required":["name","age"]}}},"chat_template_kwargs":{"enable_thinking":false},"max_tokens":64}'
if _curl "$BASE/v1/chat/completions" -H "$AUTH" -H "$CT" -d "$SCHEMA_PAYLOAD"; then
  _check "POST /v1/chat/completions (JSON schema)" 'Alice'
else
  _fail "POST /v1/chat/completions (JSON schema)" "HTTP $http_status"
fi

# 9. Tokenize
echo "--- Tokenize ---"
TOK_PAYLOAD='{"content":"Hello world","add_special":true}'
if _curl "$BASE/tokenize" -H "$AUTH" -H "$CT" -d "$TOK_PAYLOAD"; then
  _check "POST /tokenize" '"tokens"'
else
  _fail "POST /tokenize" "HTTP $http_status"
fi

# 10. Metrics
echo "--- Observability ---"
if _curl "$BASE/metrics" -H "$AUTH"; then
  _check "GET /metrics" 'llamacpp'
else
  _skip "GET /metrics (likely disabled — set LLAMA_ARG_ENDPOINT_METRICS=true)"
fi

if _curl "$BASE/slots" -H "$AUTH"; then
  _check "GET /slots" 'is_processing'
else
  _skip "GET /slots"
fi

# 11. Props
if _curl "$BASE/props" -H "$AUTH"; then
  _check "GET /props" '"total_slots"'
else
  _fail "GET /props" "HTTP $http_status"
fi

# 12. Multimodal image (conditional — mmproj may not be loaded yet)
echo "--- Multimodal image (conditional) ---"
MM_PAYLOAD='{"model":"gemma4","messages":[{"role":"user","content":[{"type":"image_url","image_url":{"url":"https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/PNG_transparency_demonstration_1.png/280px-PNG_transparency_demonstration_1.png"}},{"type":"text","text":"What colors are visible? One word."}]}],"max_tokens":32}'
if _curl "$BASE/v1/chat/completions" -H "$AUTH" -H "$CT" -d "$MM_PAYLOAD" 2>/dev/null; then
  if echo "$r" | grep -qE '"content"'; then
    _pass "POST /v1/chat/completions (multimodal image)"
  else
    _skip "POST /v1/chat/completions (multimodal image) — unexpected response"
  fi
else
  _skip "POST /v1/chat/completions (multimodal image) — mmproj may still be downloading"
fi

# ── Summary ──────────────────────────────────────────────────────────────────

echo ""
echo "=== Results: $pass passed, $fail failed, $skip skipped ==="

if [[ $fail -gt 0 ]]; then
  echo ""
  echo "Some tests FAILED. Check logs: docker compose --profile server logs -f"
  exit 1
fi
