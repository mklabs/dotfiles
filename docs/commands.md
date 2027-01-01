# Commands

Everything this PowerShell profile adds: functions, aliases, key bindings, and tab completions. Rendered at the terminal with `dotfiles-command` (via `glow`); `dotfiles-help` prints a compact list of commands.

## Help

| Command | Description | Source |
|---------|-------------|--------|
| `dotfiles-help [-c]` | Compact list of all commands parsed from this file (flat by default, grouped by category with `-c`) | `utils/dotfiles-help.ps1` |
| `dotfiles-command` | Render the full command reference (`docs/commands.md`) via `glow` | `utils/dotfiles-help.ps1` |

## File system & navigation

| Command | Description | Source |
|---------|-------------|--------|
| `cd <dir>` | Smart directory jump via zoxide (`z`) | `after/zoxide.ps1` |
| `ls` | eza listing, `-a --color=always --git` (alias of `lls`) | `after/alias.ps1`, `utils/eza.ps1` |
| `ll` | eza long listing with icons (`--long --git --icons=always`) | `utils/eza.ps1` |
| `lll` | eza long listing, no icons | `utils/eza.ps1` |
| `tree` | eza tree view, `-T --level=2` | `utils/eza.ps1` |
| `y` | Launch yazi file manager; `cd` to its cwd on exit | `init/yazi.ps1` |
| `cat <file>` | Read files via `bat -pp` | `utils/bat.ps1` |
| `touch <path>` | Create empty file, or bump `LastWriteTime` if it exists | `utils/touch.ps1` |
| `pwdd` | Print current directory as a plain path (unix-style, no table) | `utils/pwd.ps1` |
| `pwdc` | Copy current directory path to the clipboard | `utils/pwd.ps1` |
| `envpath` | Split `PATH` and fuzzy-filter the entries with fzf | `utils/envpath.ps1` |
| `which <cmd>` | Print the resolved path of a command | `utils/which.ps1` |
| `dd` | Disk usage via `pdu --top-down -d 2` (binary format) | `utils/pdu.ps1` |
| `la`, `ls`, `cp`, `rm`, … | GNU coreutils commands, rewritten to `coreutils\cmd\*.cmd` at the readline level | `utils/core-utils.ps1` |
| `coreutils-detach [-Path]` | Strip the installer-injected coreutils block from the profile, leaving `utils/core-utils.ps1` as the source | `utils/coreutils-detach.ps1` |

## Git & commit helpers

| Command | Description | Source |
|---------|-------------|--------|
| `g` | `git` | `after/alias.ps1` |
| `lg` | `lazygit` | `after/alias.ps1` |
| `cm [-Copy]` | Commit message for staged changes (unstaged if none staged) on stdout only; `-Copy` copies it with `Set-Clipboard`; runs on `opencode/deepseek-v4.1-flash-free` (override with `$env:OC_COMMIT_MODEL`) | `utils/opencode.ps1` |
| `cmr [-Copy]` | Same as `cm`, with the agent reviewing the changes first | `utils/opencode.ps1` |
| `lazygit-cm` | Generate a `cm` message and open git's editor pre-filled (lazygit `<c-g>` binding) | `utils/lazygit.ps1` |
| `cmtui` | Prefill the opencode TUI with a commit-message prompt (`opencode --prompt`); uses the configured default model | `utils/opencode.ps1` |
| `cmtuir` | Same as `cmtui`, prefixed with `/review` | `utils/opencode.ps1` |
| `oc-help` | Show the `opencode.ps1` header (lines 1–28) via `bat` | `utils/opencode.ps1` |
| `och [-Query <text>] [-Copy] [-NoShell] [--help]` | Fuzzy-search opencode prompt history with fzf (`--help` prints usage) | `utils/opencode-history.ps1` |

## Editors

| Command | Description | Source |
|---------|-------------|--------|
| `vim` | `nvim` | `after/alias.ps1` |
| `nvc` | `nvim` with `NVIM_APPNAME=nvim.custom` | `utils/nvim.ps1` |
| `nvk` | `nvim` with `NVIM_APPNAME=nvim.kickstart` | `utils/nvim.ps1` |
| `nvl` | `nvim` with `NVIM_APPNAME=nvim.lazy` | `utils/nvim.ps1` |
| `nva` | `nvim` with `NVIM_APPNAME=nvim.advent` | `utils/nvim.ps1` |
| `nvmk` | `nvim` with `NVIM_APPNAME=nvim.mklabs-advent` | `utils/nvim.ps1` |
| `nvr` | `nvim` with `NVIM_APPNAME=nvim.rust` (LazyVim + rust-analyzer) | `utils/nvim.ps1` |
| `nvapp <name>` | Launch `nvim` with `NVIM_APPNAME=<name>`; restores the previous value when nvim exits | `utils/nvim.ps1` |

The `nv*` launchers restore `NVIM_APPNAME` on exit, so a later bare `nvim` still opens the default config.

## Rex terminal helpers

| Command | Description | Source |
|---------|-------------|--------|
| `quake [cmd]` | Toggle the top-pinned Rex Quick Terminal; with `cmd`, run it in Quick Terminal | `utils/windows-terminal.ps1` |
| `q` | `quake` | `after/alias.ps1` |
| `qtop` | Run `btop` automatically in Rex Quick Terminal | `utils/windows-terminal.ps1` |
| `floatingterm [cmd]` | Open a separate Rex window, or run a command in it | `utils/windows-terminal.ps1` |
| `f` | `floatingterm` | `after/alias.ps1` |
| `ftop` | Run `btop` automatically in Rex Quick Terminal | `utils/windows-terminal.ps1` |

## Tapo / Kasa devices

Requires `$env:KASA_USERNAME` and `$env:KASA_PASSWORD`.

| Command | Description | Source |
|---------|-------------|--------|
| `tapo <light\|tv> <cmd>` | Run a kasa command against the light (192.168.0.133) or TV (192.168.0.153) | `utils/tapo.ps1` |
| `tapojson <light\|tv> <cmd>` | Same, with `--json` output | `utils/tapo.ps1` |
| `bulb <cmd>` | Light shortcuts: `state`, `info`, `on`, `off`, `dimm`/`down`, `brighten`/`up`; no arg toggles | `utils/tapo.ps1` |

## Processes & ports

| Command | Description | Source |
|---------|-------------|--------|
| `listening [-All]` | List processes with listening ports (loopback only by default, all with `-All`) | `utils/listening.ps1` |
| `pk [-All]` | fzf-select a listening process and kill it after a `Y/n` confirm | `utils/listening.ps1` |

## Media, web & misc

| Command | Description | Source |
|---------|-------------|--------|
| `ffc [--name N] [--output P] [--list] [--fuzzy] [--audio] [--max-size MB] [--crf N] [--help]` | Convert the latest OBS MKV (`W:\Media\OBS\<yyyy-MM>`) to a share-friendly MP4: HDR->SDR tone-map, 8-bit H.264 High (never Hi10P), `+faststart`, two-pass sized to `--max-size` (default 10 MB); audio stripped unless `--audio`; `--help`/`-h` prints usage | `utils/ffmpeg.ps1` |
| `ffsplit [--name N] [--output DIR] [--list] [--fuzzy] [--audio] [--max-size MB] [--parts N] [--segment S] [--crf N] [--snap] [--force]` | Slice the latest OBS MKV into `part01.mp4…` in `<stem>_split\`, each part encoded with `ffc`'s settings and two-pass sized so no part exceeds `--max-size` (default 10 MB); `--segment` sets seconds per part (default 20), `--parts` overrides the count, `--snap` moves cuts onto speech pauses, `--force` overwrites | `utils/ffmpeg.ps1` |
| `htmlqq <url> <selector> [theme]` | `curl` + `htmlq` + `bat` (Nord theme) for a selector | `utils/htmlq.ps1` |
| `htmlqqt <url> <selector>` | Same, but pick the bat theme via fzf | `utils/htmlq.ps1` |
| `work [minutes=30]` | Pomodoro work timer, toast notification when done | `utils/pomodoro.ps1` |
| `rest [minutes=10]` | Pomodoro break timer, toast notification when done | `utils/pomodoro.ps1` |
| `llama-qwen-test` | Start `llama-server` serving `unsloth/Qwen3.6-35B-A3B-GGUF` on port 8033 | `utils/llama.cpp.ps1` |
| `ocp <dest>` | fzf-select files from the Obsidian vault and copy them to `<dest>` | `utils/obsidian.ps1` |

## Misc aliases

| Alias | Target |
|-------|--------|
| `vim` | `nvim` |
| `g` | `git` |
| `grep` | `findstr` |
| `open` | `start` |
| `q` | `quake` |
| `f` | `floatingterm` |
| `ls` | `lls` |
| `lg` | `lazygit` |
| `oc` | `opencode` |
| `cd` | `z` (zoxide) |

## Key bindings

| Binding | Description | Source |
|---------|--------|--------|
| `Ctrl+d` | Delete char, or exit the session at an empty prompt | `init/init.ps1` |
| `Ctrl+f` | PSFzf provider | `init/prompt.ps1` |
| `Ctrl+r` | PSFzf reverse history | `init/prompt.ps1` |
| `Ctrl+t` | tv smart autocomplete for the current command | `utils/tv.ps1` |
| `Ctrl+Alt+O` | Fuzzy-search opencode prompt history (replaces the buffer); `Ctrl+O` and `Ctrl+Shift+O` are unaffected | `utils/opencode-history.ps1` |

Full Emacs-mode reference, including every stock PSReadLine binding: [`keybindings.md`](keybindings.md).

## Tab completions

| Command | Source |
|---------|--------|
| `deno` | `completions/deno.completions.ps1` |
| `docker` | `completions/docker.completions.ps1` (`DockerCompletion`) |
| `git` | `completions/git.completions.ps1` (`posh-git`) |
| `gh` | `completions/github.completions.ps1` |
| `just` | `completions/just.ps1` |
| `rex` | `completions/rex.ps1` (`rex completion powershell`, loaded on first Tab) |
| `starship` | `completions/starship.ps1` (`starship completions power-shell`, loaded on first Tab) |
| `winget` | `completions/winget.completions.ps1` |
| `tv` | `utils/tv.ps1` (native argument completer) |
| `choco` | `init/chocolatey.ps1` |

Generated snippets from `starship`, `zoxide`, `gh`, `rex`, and `just` are cached in `%LOCALAPPDATA%\PowerShell\profile-cache` by `_Get-GeneratedScript` (`init/cache.ps1`). The cache name includes the command name, executable name, size, timestamp, arguments, and environment, so tool upgrades regenerate automatically.

Heavy modules load lazily: `posh-git` and `DockerCompletion` on the first `git` or `docker` completion, `chocolateyProfile` on the first `choco` completion or `refreshenv`/`Update-SessionEnvironment`, `PSFzf` on the first `Ctrl+f` or `Ctrl+r`, and `Terminal-Icons` on the first formatted file listing (its format file is loaded at startup). The `gh`, `just`, `rex`, `starship`, and `deno` completions also register bootstrap completers and load their scripts on first Tab; the `deno` payload lives in `completions/deno/deno.completions.ps1`.

## Prompt & shell features

- **Starship** prompt with Windows Terminal same-directory integration (`Invoke-Starship-PreCommand`) - `init/prompt.ps1`, config in `starship/` (see `starship/README.md` for the `right`/`pill`/`pill-right`/`minimal` clock flavors)
- **Terminal-Icons** file/type icons - `init/prompt.ps1`
- **PSReadLine** history prediction (ListView; interactive consoles only) - `init/prompt.ps1`
- **just `try` integration** - lazily loads `jt` on first use by running `just --justfile E:/Projects/Temp/temp/justfile try init --powershell` - `utils/try.ps1`

## Starship

| Command | Description | Source |
|---------|-------------|--------|
| `starship-flavor [<name>] [-i\|--interactive] [-s\|--save]` | List, switch, or save the active Starship clock flavor; `-i` picks with fzf, `--save` writes `starship/default` | `utils/starship.ps1` |

## Dependencies

PowerShell modules are vendored in `Modules/` at the repo root (the live user module path), so no `Install-Module` is needed:

- **BurntToast** - toast notifications (`work`, `rest`)
- **DockerCompletion** - `docker` completions
- **posh-git** - `git` completions
- **PSFzf** - `Ctrl+f` provider and `Ctrl+r` reverse-history search
- **Terminal-Icons** - file and type icons

External tools expected on `PATH`:

- **bat** - `cat` replacement, previews, `oc-help`
- **btop** - `qtop`, `ftop`
- **curl** - `htmlqq`, `htmlqqt`
- **eza** - `lls`/`ls`, `ll`, `lll`, `tree`
- **ffmpeg**, **ffprobe** - `ffc`, `ffsplit`
- **fzf** - `och`, `pk`, `envpath`, `ocp`, `htmlqqt`, `--fuzzy` pickers
- **git** - `g`, `cm`, `cmr`, `lazygit-cm`
- **glow** - `dotfiles-command`
- **GNU coreutils** - `la`, `ls`, `cp`, `rm`, and other rewrites at the readline level (run `coreutils-detach` after upgrades)
- **htmlq** - `htmlqq`, `htmlqqt`
- **jq** - `bulb`, `tapojson`
- **just** - `try` integration (`jt`, loaded on first use)
- **kasa** (python-tapo) - `tapo`, `tapojson`, `bulb`
- **lazygit** - `lg`, `lazygit-cm`
- **llama.cpp** (`llama-server`) - `llama-qwen-test`
- **nvim** - `vim`, `nv*` launchers
- **Obsidian CLI** (`obsidian`) - `ocp`
- **opencode** - `oc`, `cm`, `cmr`, `cmtui`, `cmtuir`
- **pdu** - `dd`
- **rex** - `quake`, `q`, `qtop`, `floatingterm`, `f`, `ftop`, and `rex` completions
- **starship** - shell prompt
- **tv** - `Ctrl+t` smart autocomplete
- **yazi** - `y`
- **zoxide** - `z`, `cd`

CLIs with optional tab completions: `choco`, `deno`, `docker`, `gh`, `winget`; see Tab completions above.

Environment variables:

- `KASA_USERNAME`, `KASA_PASSWORD` - required by `tapo`, `tapojson`, `bulb`
- `OC_COMMIT_MODEL` - optional override for the model used by `cm` and `cmr`
- `EDITOR` or `git config core.editor` - editor opened by `lazygit-cm`
- `DEBUG_PWSH` - set to any value to print per-script load timings (see README)
- `STARSHIP_CONFIG` - optional override for the Starship config path; defaults to the flavor in `starship/default` (initially `pill-right`)