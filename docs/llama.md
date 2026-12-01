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
| `lc use subagent` | start 35B-A3B, 4 slots, 512 K shared pool |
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
| `subagent` | Qwen3.6-35B-A3B `UD-Q8_K_XL` (3 B active) | 4 × up to 128 K, 512 K shared | ~83 t/s single, ~153 t/s at 4 streams | ~39 GiB |

Which one:

- **`main`** when *you* are talking to the model: long sessions, 128–256 K of
  context, real reasoning. The engram table is lazily mmapped (`-lzm on`), which
  is what keeps a 125 B model at 62 GiB.
- **`subagent`** when a cloud model orchestrates and this machine only executes
  parallel workers. Four slots, low reasoning effort, cheap prefill.

Do not run both: 62 + 39 GiB plus macOS does not fit in 128 GiB.

## Endpoint

- Base URL: `http://<host>:8080/v1` (OpenAI-compatible)
- Model ids: `qwen3.8-flash-next` and `qwen3.6-35b-a3b` (the `--alias` values)
- Auth: `Authorization: Bearer $LLAMA_API_KEY`
- Also exposed: `/v1/models`, `/props`, `/slots`, `/metrics`

The model id in a request must match the loaded alias; changing profiles changes
the id.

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
