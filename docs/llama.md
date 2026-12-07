# Local models: `lc`

`lc` is a single command for running local Qwen models with
[llama.cpp](https://github.com/ggml-org/llama.cpp) on port 8080. It starts one
model at a time, exposes an OpenAI-compatible API, and is meant to be reached
from other machines on the LAN.

The profiles exist because the models play two different roles: one you talk to
directly, one runs subagents spawned by a cloud orchestrator.

## Quick start

```zsh
lc use main        # Flash-Next: you drive it
lc status          # what is loaded
lc stop            # stop the server
lc help            # everything else
```

The server runs in the foreground; Ctrl-C stops it. `lc use` stops whatever is
already listening on the port first.

## Subcommands

| Command | Does |
|---|---|
| `lc use main` | start Flash-Next, 3 slots, 384 K shared pool |
| `lc use subagent` | start Qwen4-35B-A3B, 2 slots, 512 K shared pool |
| `lc status` | model id, context, params, size, token and slot counters |
| `lc stop` | TERM the server, KILL after ~15 s if needed |
| `lc bench` | `llama-bench` pp512/tg128 over the cached quants |
| `lc help [command]` | general page, or `use`/`status`/`stop`/`bench`/`main`/`subagent` |

Extra arguments after the profile are passed through to `llama-server`, so
`lc use main -v` gives the verbose load log (buffer sizes, KV allocation).

## Profiles

| Profile | Model | Slots / pool | Decode | Resident |
|---|---|---|---|---|
| `main` | Qwen3.8-Flash-Next `UD-Q3_K_XL` (125 B MoE + 51 B engram, 6 B active) | 3 × up to 128 K, 384 K shared | ~44 t/s | ~62 GiB |
| `subagent` | Qwen4-35B-A3B `UD-Q4_K_XL` (35 B MoE + 20 B engram, 3 B active) | 2 × up to 256 K, 512 K shared | ~84 t/s single, ~123 t/s at 2 streams | ~33 GiB |

Which one:

- **`main`** when *you* are talking to the model: long sessions, 128–256 K of
  context, real reasoning. The engram table is lazily mmapped (`-lzm on`), which
  is what keeps a 125 B model at 62 GiB.
- **`subagent`** when a cloud model orchestrates and this machine only executes
  parallel workers. Two slots, low reasoning effort, cheap prefill.

Do not run both: 62 + 33 GiB plus macOS does not fit in 128 GiB.

`subagent` needs a llama.cpp built after 2026-12-03: Qwen4 uses the `qwen4exp`
architecture, which Homebrew's 1.1.1 does not carry. `lc` uses `$LLAMA_SERVER`
when it is executable, so point that at a source build (default
`~/dev/llama.cpp-master/build/bin/llama-server`) and both profiles run it.

## Endpoint

- Base URL: `http://<host>:8080/v1` (OpenAI-compatible)
- Model ids: `qwen3.8-flash-next` and `qwen4-35b-a3b` (the `--alias` values)
- Auth: `Authorization: Bearer $LLAMA_API_KEY`
- Also exposed: `/v1/models`, `/props`, `/slots`, `/metrics`

The model id in a request must match the loaded alias; changing profiles changes
the id.

## Opencode integration

[opencode](https://opencode.ai) reaches the same endpoint through its
`openai-compatible` provider. This is the subset of
`~/.config/opencode/opencode.jsonc` that wires the two profiles in; the rest of
the file is opencode-global.

```jsonc
{
  "providers": {
    "llama.cpp-macstudio": {
      "name": "llama-server (macstudio)",
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {
        "baseURL": "http://localhost:8080/v1",
        "apiKey": "{env:LLAMA_API_KEY}",
        "headerTimeout": 900000,
        "chunkTimeout": 900000
      },
      "compatibility": {
        "reasoningField": "reasoning_content",
        "maxTokensField": "max_tokens",
        "supportsPromptCacheKey": false
      },
      "models": {
        "qwen3.8-flash-next": {
          "name": "macstudio qwen3.8-flash-next",
          "limit": { "context": 262144, "output": 65536 }
        },
        "qwen4-35b-a3b": {
          "name": "macstudio qwen4-35b-a3b",
          "limit": { "context": 524288, "output": 65536 }
        }
      }
    }
  },
  "agents": {
    "local-coder": {
      "mode": "subagent",
      "model": "llama.cpp-macstudio/qwen4-35b-a3b",
      "temperature": 1.0,
      "top_p": 0.95,
      "steps": 40
    },
    "local-coder-deep": {
      "mode": "subagent",
      "model": "llama.cpp-macstudio/qwen3.8-flash-next",
      "temperature": 1.0,
      "top_p": 0.95,
      "steps": 60
    }
  }
}
```

- **`{env:LLAMA_API_KEY}`** resolves to the same bearer token `lc` serves with,
  so the key stays in one file.
- **`limit.context` is a hard cap opencode enforces per model.** It must not
  exceed the per-slot context the server was started with: `lc use subagent`
  gives 2 × 256 K, while `lc use main` currently gives 3 × 128 K from
  `-c 393216` (raise to `786432` for 3 × 256 K). `output` is carved out of that
  budget, so `context: 262144, output: 65536` leaves ~192 K of input room.
- **`headerTimeout` / `chunkTimeout` of 15 min** cover a cold 256 K prefill,
  which can take minutes on the 35B.
- **Omit the top-level `"model"`** (or point it at a local model) so a mode
  switch does not fall back to a cloud default.

## Environment

| Variable | Default | Use |
|---|---|---|
| `LLAMA_PORT` | `8080` | listening port |
| `LLAMA_HOST_IP` | `0.0.0.0` | bind address; use `127.0.0.1` behind an SSH tunnel |
| `LLAMA_API_KEY` | read from file | bearer token; exported at shell start |
| `LLAMA_API_KEY_FILE` | `~/.config/llama/api_key` | key file, mode 600 |
| `LLAMA_BASE_URL` | `http://localhost:$LLAMA_PORT/v1` | used by `lc status` |
| `LLAMA_LOG_DIR` | `~/.cache/llama/logs` | reserved for logs |

The key is never committed. `autoload/utils/llama.cpp.zsh` exports
`LLAMA_API_KEY` from the file when the variable is unset, and opencode reads the
same value through `{env:LLAMA_API_KEY}`.

## Completion

`autoload/completions/lc.zsh` registers one function for the whole command:

| Typed | Completes |
|---|---|
| `lc <TAB>` | `use`, `status`, `stop`, `bench`, `help` |
| `lc use <TAB>` | `main`, `subagent`, with slot/pool hints |
| `lc use main <TAB>` | file paths for passthrough args |
| `lc help <TAB>` | the command list |
| `lc status`, `lc stop`, `lc bench` | `-h` / `--help` |

Upstream llama-server flags are not duplicated; `llama-server --help` is the
source of truth.

## Notes

- **One model at a time.** The helper stops the current server on every
  `lc use`, so slots are shared within a model, not across models.
- **Prompt cache matters more than context.** `-cram`, `--cache-idle-slots` and
  `-ctxcp` are set so agent turns and subagent bursts reuse prefill. A cold
  128 K prefill takes minutes.
- **Reasoning is not preserved across turns** by default
  (`--no-reasoning-preserve` plus a token budget), which keeps context growth
  predictable. Raise the budget or drop the flag in the profile if a task needs
  its full thinking trace.
- **`-ngl 99` is explicit** because `--fit on` is llama.cpp's default and will
  silently move layers to the CPU, which wrecks prefill.
- **Local is opportunistic.** Agent workflows fall back to the orchestrator's
  cloud model when the host is busy, running the other profile, or unreachable.
  Check `lc status` before dispatching, and let the orchestrator take the task
  when neither profile is ready.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `LLAMA_API_KEY is empty` | create `~/.config/llama/api_key` or export the variable |
| `401` from the API | missing/incorrect bearer token |
| `no server on http://...` | profile not started, or wrong `LLAMA_PORT` |
| port already in use | another `llama-server`; `lc stop`, or `lsof -i :8080` |
| request rejected for model id | client asks for the other profile's alias |
| very slow prefill | cold context, or layers fell back to CPU (check `lc use main -v`) |
| system under memory pressure | run one profile only; check `RSS` from `lc status` |

## Where the numbers come from

The measurements, quant tradeoffs, concurrency sweep and design notes live in
the local research archive for this setup, kept outside this repository. That
page also records what was rejected (Q4/Q2 quants, the 27B, YaRN at 1 M) and the
corrections that measurement forced.
