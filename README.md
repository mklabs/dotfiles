# PowerShell Profile

Personal PowerShell configuration with autoload scripts, aliases, completions, and utility functions.

## Quick Start

1. **Clone repository**: `git clone -b windows https://github.com/mklabs/dotfiles.git ~/Documents/PowerShell`
2. **Debug loading**: Set `$env:DEBUG_PWSH=1` to see load times for each script (optional)

## Structure

Scripts are automatically loaded via `Microsoft.PowerShell_profile.ps1`. To add new scripts, simply create a new `.ps1` file in the appropriate directory based on the desired loading time.

| Directory | Purpose |
|-----------|---------|
| `autoload/init/` | Initialization (prompt, modules, tools) |
| `autoload/completions/` | Tab completion definitions |
| `autoload/utils/` | Utility functions and aliases |
| `autoload/after/` | Post-initialization (aliases, settings) |

Workflow:

- Edit scripts in appropriate `autoload/` subdirectory
- Changes take effect on next shell startup or after sourcing

## Key Commands

| Command | Description |
|---------|-------------|
| `lls` (`ls`), `ll`, `lll`, `tree` | eza-based listings |
| `tapo [light\|tv] <cmd>` | Control Tapo/Kasa devices |
| `bulb <cmd>` | Light shortcuts (`state`, `info`, `on`, `off`, `dimm`/`down`, `brighten`/`up`); no argument toggles |
| `nvim` | Neovim editor |
| `lg` | lazygit |
| `z <dir>` | zoxide smart cd |
| `cmm`, `cmmr`, `cmtui`, `cmtuir` | Commit message helpers via opencode |
| `och` | Fuzzy-search opencode prompt history (`Ctrl+Alt+O` in the prompt) |

See [`docs/keybindings.md`](docs/keybindings.md) for the full prompt key map (custom bindings plus the stock Emacs map).

## Dependencies

External tools required:
- **Starship** - Shell prompt
- **PSFzf** - Fuzzy finder (`Ctrl+f`, `Ctrl+r`)
- **Terminal-Icons** - File icons
- **posh-git** - Git status
- **BurntToast** - Toast notifications
- **bat** - `cat` replacement
- **curl** - HTTP requests (`htmlqq`)
- **eza** - Modern `ls` replacement
- **fzf** - Fuzzy finder used by `och`, `pk`, `envpath`, `ocp`, …
- **glow** - Renders `docs/commands.md` (`dotfiles-command`)
- **GNU coreutils** - `ls`/`cp`/`rm`/… rewrites at the readline level (run `coreutils-detach` after upgrades)
- **htmlq** - HTML selector extraction (`htmlqq`)
- **jq** - JSON parsing (`bulb`, `tapojson`)
- **just** - `try` integration at startup
- **kasa** - Tapo device control
- **lazygit** - Git TUI (`lg`)
- **llama.cpp** (`llama-server`) - `llama-qwen-test`
- **nvim** - Editor (`vim`)
- **Obsidian CLI** (`obsidian`) - `ocp`
- **pdu** - Disk usage (`dd`)
- **tv** - Smart autocomplete (`Ctrl+t`)
- **yazi** - File manager (`y`)
- **zoxide** - Smart directory jumping

## Debugging

Set debug mode for load timing:

```powershell
$env:DEBUG_PWSH=1
```

## Tapo Notes

- Set `KASA_USERNAME` and `KASA_PASSWORD` environment variables for Tapo/Kasa device control
- Add to your profile: `$env:KASA_USERNAME="your-email"` and `$env:KASA_PASSWORD="your-password"`

