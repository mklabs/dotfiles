# zsh Profile

Personal zsh configuration for macOS with Starship prompt, fzf, and utility functions.

## Setup

1. Install dependencies via Homebrew:
   ```
   brew install starship fzf zsh-autosuggestions zsh-syntax-highlighting eza yazi caarlos0/tap/timer terminal-notifier zoxide
   ```

2. Clone to `~/.dotfiles` and symlink:
   ```
   git clone -b osx https://github.com/mklabs/dotfiles.git ~/.dotfiles
   ln -s ~/.dotfiles/.zshrc ~/.zshrc
   ```

## Structure

```
autoload/
├── init/        # Core init: Starship, fzf, yazi
├── completions/ # Tab completion definitions
├── utils/       # Utility functions (see Utilities below)
└── after/       # Post-init: zoxide, aliases
```

Docs live in `docs/`. Scripts load automatically from `.zshrc`.

## Utilities

| File | Commands | What |
|---|---|---|
| `eza.zsh` | `lls`, `ll`, `lll`, `tree` | eza listings; `tree` shadows the `tree` binary |
| `htmlq.zsh` | `htmlqq`, `htmlqqt` | query HTML with htmlq |
| `llama.cpp.zsh` | `lc` | local llama.cpp serving — see [docs/llama.md](docs/llama.md) |
| `nvim.zsh` | `nvc`, `nvk`, `nvl`, `nva`, `nvmk` | Neovim with alternate `NVIM_APPNAME` configs |
| `opencode.zsh` | `cmm`, `cmmr`, `cmtui`, `cmtuir`, `oc-help` | AI-generated commit messages |
| `pomodoro.zsh` | `work`, `rest` | 60/10 minute timers with notifications |
| `try.zsh` | `jt` | experiment navigator for the local archive (needs `just`) |
| `tv.zsh` | `tv` | television shell integration and completion |

`lc help` documents the serving command at runtime; each script's header
documents the rest.

## Debugging

```zsh
DEBUG_ZSH=1  # See load times for each script
. ~/.zshrc   # Source to reload
```

## Key Tools

- **Starship** - Cross-shell prompt
- **fzf** - `Ctrl+f` (files), `Ctrl+r` (history)
- **yazi** - `y` command for file manager with cwd sync
- **eza** - `ls` replacement
- **timer** - Pomodoro timer with notifications
- **zoxide** - `z` for smart directory jumping

## macOS-Specific

- Clipboard: `pbcopy`, `pbpaste`
- Notifications: `terminal-notifier`
