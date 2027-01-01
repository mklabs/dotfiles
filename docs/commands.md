# Commands

Everything this zsh profile adds: functions, aliases, key bindings, and tab completions. Rendered at the terminal with `dotfiles-command` (via `glow`); `dotfiles-help` prints a compact list of commands.

## Help

| Command | Description | Source |
|---------|-------------|--------|
| `dotfiles-help [-c]` | Compact list of all commands parsed from this file (flat by default, grouped by category with `-c`) | `utils/dotfiles-help.zsh` |
| `dotfiles-command` | Render the full command reference (`docs/commands.md`) via `glow` | `utils/dotfiles-help.zsh` |

## File system & navigation

| Command | Description | Source |
|---------|-------------|--------|
| `cd <dir>` | Smart directory jump via zoxide (`z`) | `after/zoxide.zsh` |
| `ls` | eza listing, `-a --color=always --git` (alias of `lls`) | `after/alias.zsh`, `utils/eza.zsh` |
| `ll` | eza long listing with icons (`--long --git --icons=always`) | `utils/eza.zsh` |
| `lll` | eza long listing, no icons | `utils/eza.zsh` |
| `tree` | eza tree view, `-T --level=2` | `utils/eza.zsh` |
| `y` | Launch yazi file manager; `cd` to its cwd on exit | `init/yazi.zsh` |
| `cat <file>` | Read files via `bat -pp` | `utils/bat.zsh` |

## Git & commit helpers

| Command | Description | Source |
|---------|-------------|--------|
| `g` | `git` | `after/alias.zsh` |
| `lg` | `lazygit` | `after/alias.zsh` |
| `oc` | `opencode` | `after/alias.zsh` |
| `cm [-c\|--copy]` | Commit message for staged changes (unstaged if none staged) on stdout only; `-c` copies it with `pbcopy`; runs on `opencode/deepseek-v4.1-flash-free` (override with `$OC_COMMIT_MODEL`) | `utils/opencode.zsh` |
| `cmr [-c\|--copy]` | Same as `cm`, with the agent reviewing the changes first | `utils/opencode.zsh` |
| `lazygit-cm` | Generate a `cm` message and open git's editor pre-filled (lazygit `<c-g>` binding) | `utils/lazygit.zsh` |
| `cmtui` | Prefill the opencode TUI with a commit-message prompt (`opencode --prompt`); uses the configured default model | `utils/opencode.zsh` |
| `cmtuir` | Same as `cmtui`, prefixed with `/review` | `utils/opencode.zsh` |
| `oc-help` | Show the `opencode.zsh` header via `bat` | `utils/opencode.zsh` |
| `och [--query <text>] [--copy] [--no-shell] [--help]` | Fuzzy-search opencode prompt history with fzf (`--help` prints usage) | `utils/opencode-history.zsh` |

## Editors

| Command | Description | Source |
|---------|-------------|--------|
| `vim` | `nvim` | `after/alias.zsh` |
| `nvc` | `nvim` with `NVIM_APPNAME=nvim.custom` | `utils/nvim.zsh` |
| `nvk` | `nvim` with `NVIM_APPNAME=nvim.kickstart` | `utils/nvim.zsh` |
| `nvl` | `nvim` with `NVIM_APPNAME=nvim.lazy` | `utils/nvim.zsh` |
| `nva` | `nvim` with `NVIM_APPNAME=nvim.advent` | `utils/nvim.zsh` |
| `nvmk` | `nvim` with `NVIM_APPNAME=nvim.mklabs-advent` | `utils/nvim.zsh` |
| `nvr` | `nvim` with `NVIM_APPNAME=nvim.rust` (LazyVim + rust-analyzer) | `utils/nvim.zsh` |
| `nvapp <name>` | Launch `nvim` with `NVIM_APPNAME=<name>`; restores the previous value when nvim exits | `utils/nvim.zsh` |

The `nv*` launchers set `NVIM_APPNAME` only for that invocation, so a later bare `nvim` still opens the default config.

## Processes & ports

| Command | Description | Source |
|---------|-------------|--------|
| `listening [--all]` | List processes with listening TCP ports (loopback only by default, all with `--all`) | `utils/listening.zsh` |
| `pk [--all]` | fzf-select a listening process and kill it after a `Y/n` confirm | `utils/listening.zsh` |

## Media, web & misc

| Command | Description | Source |
|---------|-------------|--------|
| `ffc [--name N] [--output P] [--list] [--fuzzy] [--audio] [--max-size MB] [--crf N] [--help]` | Convert the latest OBS MKV (`$OBS_DIR/<yyyy-MM>`, default `~/Movies/OBS`) to a share-friendly MP4: HDR->SDR tone-map, 8-bit H.264 High (never Hi10P), `+faststart`, two-pass sized to `--max-size` (default 10 MB); audio stripped unless `--audio`; `--help`/`-h` prints usage | `utils/ffmpeg.zsh` |
| `ffsplit [--name N] [--output DIR] [--list] [--fuzzy] [--audio] [--max-size MB] [--parts N] [--segment S] [--crf N] [--snap] [--force]` | Slice the latest OBS MKV into `part01.mp4…` in `<stem>_split/`, each part encoded with `ffc`'s settings and two-pass sized so no part exceeds `--max-size` (default 10 MB); `--segment` sets seconds per part (default 20), `--parts` overrides the count, `--snap` moves cuts onto speech pauses, `--force` overwrites | `utils/ffmpeg.zsh` |
| `ocp <dest>` | fzf-select files from the Obsidian vault and copy them to `<dest>` | `utils/obsidian.zsh` |
| `htmlqq <url> <selector> [theme]` | `curl` + `htmlq` + `bat` (Nord theme) for a selector | `utils/htmlq.zsh` |
| `htmlqqt <url> <selector>` | Same, but pick the bat theme via fzf | `utils/htmlq.zsh` |
| `work [minutes=30]` | Pomodoro work timer, notification when done | `utils/pomodoro.zsh` |
| `rest [minutes=10]` | Pomodoro break timer | `utils/pomodoro.zsh` |
| `lc` | Local llama.cpp serving commands and profiles — see [llama.md](llama.md) | `utils/llama.cpp.zsh` |
| `jt` | `just try` experiment navigator (`~/dev/temp`) | `utils/try.zsh` |
| `tv` | television shell integration and completion | `utils/tv.zsh` |

## Misc aliases

| Alias | Target |
|-------|--------|
| `vim` | `nvim` |
| `g` | `git` |
| `ls` | `lls` |
| `lg` | `lazygit` |
| `oc` | `opencode` |
| `cd` | `z` (zoxide) |

## Key bindings

| Binding | Description | Source |
|---------|-------------|--------|
| `Ctrl+t` | tv smart autocomplete for the current command | `utils/tv.zsh` |
| `Ctrl+r` | tv shell history search (replaces fzf's default Ctrl+r binding) | `utils/tv.zsh` |
| `Ctrl+x Ctrl+o` | Fuzzy-search opencode prompt history and replace the buffer with the selected prompt (`och`) | `utils/opencode-history.zsh` |

## Tab completions

| Command | Source |
|---------|--------|
| `gh` | `completions/github.zsh` |
| `just` | `completions/just.zsh` (`just --completions zsh`) |
| `lc` | `completions/lc.zsh` |
| `pnpm` | `completions/pnpm.zsh` |
| `rex` | `completions/rex.zsh` (`rex completion zsh`, guarded by `command -v rex`) |
| `starship` / `zoxide` | initialized in `init/prompt.zsh` and `after/zoxide.zsh` |
| `tv` | `utils/tv.zsh` |

## Prompt & shell features

- **Starship** prompt — `init/prompt.zsh`
- **fzf** fuzzy finder key bindings and completion — `init/prompt.zsh`
- **zsh-autosuggestions** and **zsh-syntax-highlighting** — `init/prompt.zsh`
- **XDG_CONFIG_HOME** set to `~/.config` — `init/xdg.zsh`
- **just `try` integration** (`jt`) — `utils/try.zsh`
- **television** widgets (`Ctrl+t` autocomplete, `Ctrl+r` history) — `utils/tv.zsh`

## Dependencies

External tools expected on `PATH`:

- **bat** - `cat` replacement, previews, `oc-help`
- **curl** - `htmlqq`, `htmlqqt`
- **eza** - `lls`/`ls`, `ll`, `lll`, `tree`
- **ffmpeg**, **ffprobe** - `ffc`, `ffsplit`
- **fzf** - `och`, `pk`, `ocp`, `htmlqqt`, `--fuzzy` pickers
- **git** - `g`, `cm`, `cmr`, `lazygit-cm`
- **glow** - `dotfiles-command`
- **htmlq** - `htmlqq`, `htmlqqt`
- **jq** - `och`, `ffc`, `ffsplit`, opencode JSON parsing
- **just** - `jt` / `try` integration and completion
- **lazygit** - `lg`, `lazygit-cm`
- **llama.cpp** (`llama-server`) - `lc`
- **nvim** - `vim`, `nv*` launchers
- **Obsidian CLI** (`obsidian`) - `ocp`
- **opencode** - `oc`, `cm`, `cmr`, `cmtui`, `cmtuir`
- **rex** - `rex` completions
- **starship** - shell prompt
- **television** (`tv`) - `Ctrl+t` / `Ctrl+r` widgets
- **terminal-notifier** - `work`, `rest`
- **yazi** - `y`
- **zoxide** - `z`, `cd`

Environment variables:

- `OC_COMMIT_MODEL` - model override for headless `cm`/`cmr` runs (default `opencode/deepseek-v4.1-flash-free`)
- `OBS_DIR` - override the OBS recordings root (default `~/Movies/OBS`)
- `XDG_CONFIG_HOME` - set to `~/.config` in `init/xdg.zsh`
