# llama.cpp — local serving profiles
# https://github.com/ggml-org/llama.cpp
#
# One command, `lc`, with subcommands; the llama.cpp binaries keep their own
# names (llama-server, llama-bench, llama-cli) and their LLAMA_* environment.
#
#   lc use main       Flash-Next, you drive it directly (Mode A)
#   lc use subagent   Qwen4-35B-A3B, a cloud orchestrator spawns workers (Mode B)
#
# Only one server runs at a time; `lc use` swaps them. API key is read from
# LLAMA_API_KEY, falling back to $LLAMA_API_KEY_FILE (never committed).
#
# Measured on this machine (M4 Max, 128G, Metal, fa on):
#   Flash-Next UD-Q3_K_XL   pp512 642 t/s   tg128 44.2 t/s   RSS 61.9 GiB (-lzm on)
#                           KV 4.3 GiB @ 256K total (12 attn layers + QSA indexer)
#   Qwen4-35B-A3B UD-Q4_K_XL pp512 1353 t/s tg128 78.2 t/s  RSS 32.6 GiB @ 512K
#                           MTP depth 1 -> 80.7 t/s; 1/2/4 streams -> 84/123/129
#                           KV ~17 KiB/token; engram on SSD, 36 GB download
#
# Qwen4 uses the `qwen4exp` architecture, which is not in Homebrew's 1.1.1
# build. Both profiles below run the same binary, so LLAMA_SERVER points at a
# source build when one exists and falls back to PATH otherwise.
#
# Help: lc help [command]   Completion: autoload/completions/lc.zsh

LLAMA_HOST_IP="${LLAMA_HOST_IP:-0.0.0.0}"
LLAMA_PORT="${LLAMA_PORT:-8080}"
LLAMA_API_KEY_FILE="${LLAMA_API_KEY_FILE:-$HOME/.config/llama/api_key}"
LLAMA_LOG_DIR="${LLAMA_LOG_DIR:-$HOME/.cache/llama/logs}"

export LLAMA_BASE_URL="${LLAMA_BASE_URL:-http://localhost:$LLAMA_PORT/v1}"

# Qwen4 needs a llama.cpp built after 2026-12-03 (qwen4exp); Homebrew 1.1.1
# predates it. Prefer a local source build, fall back to PATH.
LLAMA_SERVER="${LLAMA_SERVER:-$HOME/dev/llama.cpp-master/build/bin/llama-server}"
LLAMA_BENCH="${LLAMA_BENCH:-$HOME/dev/llama.cpp-master/build/bin/llama-bench}"
[[ -x $LLAMA_SERVER ]] || LLAMA_SERVER=llama-server
[[ -x $LLAMA_BENCH ]] || LLAMA_BENCH=llama-bench

if [ -z "$LLAMA_API_KEY" ] && [ -f "$LLAMA_API_KEY_FILE" ]; then
  export LLAMA_API_KEY="$(<"$LLAMA_API_KEY_FILE")"
fi

# Shared by lc help and the zsh completion.
_lc_command_list() {
  print -r -- \
    'use:start a profile (main or subagent)' \
    'status:show the loaded model and counters' \
    'stop:stop the server on $LLAMA_PORT' \
    'bench:pp512/tg128 across cached quants' \
    'help:general help, or one command help'
}

_lc_require_key() {
  if [ -z "$LLAMA_API_KEY" ]; then
    echo "LLAMA_API_KEY is empty; expected $LLAMA_API_KEY_FILE" >&2
    return 1
  fi
  mkdir -p "$LLAMA_LOG_DIR"
}

_lc_stop_server() {
  local pids
  pids=$(pgrep -f "llama-server.*--port ${LLAMA_PORT}" 2>/dev/null)

  if [ -z "$pids" ]; then
    return 0
  fi

  echo "stopping llama-server (pid $pids)" >&2
  kill $pids 2>/dev/null

  local i
  for i in $(seq 1 30); do
    pgrep -f "llama-server.*--port ${LLAMA_PORT}" >/dev/null 2>&1 || return 0
    sleep 0.5
  done

  kill -9 $pids 2>/dev/null
}

_lc_help() {
  local topic="${1:-general}"

  case "$topic" in
    main|flash*)     topic=main ;;
    subagent|sub)    topic=subagent ;;
    --*|-*)          topic=general ;;
  esac

  case "$topic" in
    general)
      cat <<'EOF'
lc — local llama.cpp serving, one model at a time on :8080

USAGE
  lc use main          start Flash-Next; you drive it directly
  lc use subagent      start 35B-A3B; a cloud orchestrator spawns workers
  lc status            show loaded model, context and counters
  lc stop              stop the server on :8080
  lc bench             pp512/tg128 across cached quants
  lc help [command]    this page, or one command's help

PROFILES
  main      Qwen3.8-Flash-Next  UD-Q3_K_XL   3 slots  384K pool  ~44 t/s  62 GiB
  subagent  Qwen4-35B-A3B       UD-Q4_K_XL   2 slots  512K pool  ~84 t/s  33 GiB

ENVIRONMENT
  LLAMA_PORT        default 8080
  LLAMA_HOST_IP     default 0.0.0.0
  LLAMA_API_KEY     read from ~/.config/llama/api_key when unset
  LLAMA_BASE_URL    default http://localhost:$LLAMA_PORT/v1
  LLAMA_LOG_DIR     default ~/.cache/llama/logs

EXAMPLES
  lc use main
  lc use subagent && lc status
  lc use main -v
  lc help use
EOF
      ;;
    use)
      cat <<'EOF'
lc use — start a serving profile

USAGE
  lc use main [args...]
  lc use subagent [args...]

  main      Flash-Next, you drive it directly. 3 slots, 384K pool,
            medium reasoning effort, no preserved thinking.
  subagent  Qwen4-35B-A3B for cloud-orchestrated workers. 2 slots, 512K pool,
            MTP draft depth 1, low reasoning effort with a 4K thinking budget.

Any server already listening on $LLAMA_PORT is stopped first. Arguments after
the profile name are passed through to llama-server. For its own help use:
llama-server --help
EOF
      ;;
    main)
      cat <<'EOF'
lc use main — Flash-Next (Mode A)

Mode A: you drive the model directly. 3 slots, 384K shared pool, lazy engram
(-lzm on), medium reasoning effort, no preserved thinking.

USAGE
  lc use main [llama-server args...]

Stops any running server first. Expected: ~44 t/s decode, ~62 GiB resident.
EOF
      ;;
    subagent)
      cat <<'EOF'
lc use subagent — Qwen4-35B-A3B (Mode B)

Mode B: a cloud orchestrator plans, this box runs subagents. 2 slots, 512K
shared pool, UD-Q4_K_XL with its 20B n-gram table left on SSD, MTP draft
depth 1, low reasoning effort with a 4K budget.

USAGE
  lc use subagent [llama-server args...]

Needs llama.cpp built after 2026-12-03 (the qwen4exp architecture). Set
LLAMA_SERVER to that build, or keep it at
~/dev/llama.cpp-master/build/bin/llama-server.

Stops any running server first. Expected: ~84 t/s single stream, ~123 t/s
at 2 streams, ~33 GiB resident, 512K context. MTP depth 2 and 3 are slower.
EOF
      ;;
    status)
      cat <<'EOF'
lc status — what is loaded right now

Prints the model id, context, parameter count and size from /v1/models,
then the /metrics counters for tokens and request slots.

Requires LLAMA_API_KEY (or ~/.config/llama/api_key).
EOF
      ;;
    stop)
      cat <<'EOF'
lc stop — stop the server on $LLAMA_PORT

Finds llama-server by port, sends TERM, escalates to KILL after ~15s.
No-op when nothing is running.
EOF
      ;;
    bench)
      cat <<'EOF'
lc bench — raw throughput for cached quants

Runs llama-bench -p 512 -n 128 -fa 1 -r 3 against the cached Qwen4 Q4/Q8 and
Flash-Next quants, using $LLAMA_BENCH. Takes several minutes per model; the
server does not need to be running.
EOF
      ;;
    *)
      echo "no help for '$topic'; try: lc help" >&2
      return 1
      ;;
  esac
}

_lc_cmd_status() {
  case "${1:-}" in
    -h|--help|help) _lc_help status; return 0 ;;
  esac

  _lc_require_key || return 1

  curl -s -H "Authorization: Bearer $LLAMA_API_KEY" "$LLAMA_BASE_URL/models" |
    python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit("no server on $LLAMA_BASE_URL")
for m in d.get("data", []):
    meta = m.get("meta", {})
    print("%-24s ctx=%s train=%s params=%.1fB size=%.1fGiB" % (
        m["id"],
        meta.get("n_ctx"),
        meta.get("n_ctx_train"),
        meta.get("n_params", 0) / 1e9,
        meta.get("size", 0) / 2**30,
    ))
' || true

  curl -s -H "Authorization: Bearer $LLAMA_API_KEY" "http://localhost:${LLAMA_PORT}/metrics" 2>/dev/null |
    grep -E '^llamacpp:(tokens_predicted_total|prompt_tokens_total|prompt_tokens_cached_total|requests_processing|requests_deferred|tokens_predicted_per_second)' || true
}

_lc_cmd_stop() {
  case "${1:-}" in
    -h|--help|help) _lc_help stop; return 0 ;;
  esac
  _lc_stop_server
}

# Raw pp/tg across the quants that live in the local cache.
_lc_cmd_bench() {
  case "${1:-}" in
    -h|--help|help) _lc_help bench; return 0 ;;
  esac

  setopt local_options null_glob
  local -a models
  models=(
    "$HOME"/.cache/huggingface/hub/models--unsloth--Qwen4-35B-A3B-GGUF/snapshots/*/UD-Q4_K_XL/*-00001-of-*.gguf
    "$HOME"/.cache/huggingface/hub/models--unsloth--Qwen4-35B-A3B-GGUF/snapshots/*/UD-Q8_K_XL/*-00001-of-*.gguf
    "$HOME"/.cache/huggingface/hub/models--unsloth--Qwen3.8-Flash-Next-GGUF/snapshots/*/UD-Q3_K_XL/*-00001-of-*.gguf
  )

  if [ ${#models} -eq 0 ]; then
    echo "no cached models found" >&2
    return 1
  fi

  local m
  for m in $models; do
    echo "### ${m:t}"
    "$LLAMA_BENCH" -m "$m" -p 512 -n 128 -fa 1 -r 3 \
      -lm mmap -lzm on -ot per_layer_token_embd=CPU 2>&1 |
      grep -E '^\| (model|qwen|ggml)' || true
  done
}

# Mode A — you drive a local model directly.
# 384K shared KV pool (3 x 128K clients), per-sequence cap 384K.
# The engram table is mmapped and read on demand (-lzm), so resident stays near 62 GiB.
_lc_serve_main() {
  case "${1:-}" in
    -h|--help|help) _lc_help main; return 0 ;;
  esac

  _lc_require_key || return 1
  _lc_stop_server

  "$LLAMA_SERVER" \
    -hf unsloth/Qwen3.8-Flash-Next-GGUF:UD-Q3_K_XL \
    --alias qwen3.8-flash-next \
    -ngl 99 \
    -fa on \
    -lzm on \
    -np 3 \
    --kv-unified \
    -c 393216 \
    -ctk q8_0 \
    -ctv q8_0 \
    -cram 16384 \
    --cache-idle-slots \
    -ctxcp 4 \
    --temp 1.0 \
    --top-p 0.95 \
    --top-k 20 \
    --min-p 0.0 \
    --presence-penalty 0.0 \
    --repeat-penalty 1.0 \
    --jinja \
    -rea on \
    --reasoning-effort medium \
    --reasoning-budget 8192 \
    --no-reasoning-preserve \
    --api-key "$LLAMA_API_KEY" \
    --host "$LLAMA_HOST_IP" \
    --port "$LLAMA_PORT" \
    --metrics \
    "$@"
}

# Mode B — a cloud orchestrator plans, this machine runs subagents.
# 2 slots of up to 256K each (512K shared pool), low effort and a small thinking
# budget so each subagent pays little reasoning tax. The 20B engram table stays
# on SSD (-lm mmap -lzm on -ot), and MTP drafts one token per step: depth 1 was
# 9% faster here, depth 2 and 3 were slower.
_lc_serve_subagent() {
  case "${1:-}" in
    -h|--help|help) _lc_help subagent; return 0 ;;
  esac

  _lc_require_key || return 1
  _lc_stop_server

  "$LLAMA_SERVER" \
    -hf unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL \
    --alias qwen4-35b-a3b \
    -ngl 99 \
    -fa on \
    -lm mmap \
    -lzm on \
    -ot per_layer_token_embd=CPU \
    --spec-type draft-mtp \
    --spec-draft-n-max 1 \
    -np 2 \
    --kv-unified \
    -c 524288 \
    -ctk q8_0 \
    -ctv q8_0 \
    -cram 16384 \
    --cache-idle-slots \
    --image-min-tokens 1024 \
    --temp 1.0 \
    --top-p 0.95 \
    --top-k 20 \
    --min-p 0.0 \
    --jinja \
    -rea on \
    --reasoning-effort low \
    --reasoning-budget 4096 \
    --no-reasoning-preserve \
    --api-key "$LLAMA_API_KEY" \
    --host "$LLAMA_HOST_IP" \
    --port "$LLAMA_PORT" \
    --metrics \
    "$@"
}

_lc_cmd_use() {
  case "${1:-}" in
    -h|--help|help) _lc_help use; return 0 ;;
    '') _lc_help use; return 1 ;;
  esac

  local profile="$1"
  shift

  case "$profile" in
    main)     _lc_serve_main "$@" ;;
    subagent) _lc_serve_subagent "$@" ;;
    *)
      echo "unknown profile '$profile' (try: lc use main|subagent)" >&2
      return 1
      ;;
  esac
}

lc() {
  case "${1:-}" in
    -h|--help) _lc_help general; return 0 ;;
    help)      _lc_help "${2:-general}"; return ;;
    '')        _lc_help general; return 1 ;;
  esac

  local cmd="$1"
  shift

  case "$cmd" in
    use)    _lc_cmd_use "$@" ;;
    status) _lc_cmd_status "$@" ;;
    stop)   _lc_cmd_stop "$@" ;;
    bench)  _lc_cmd_bench "$@" ;;
    *)
      echo "unknown command '$cmd' (try: lc help)" >&2
      return 1
      ;;
  esac
}
