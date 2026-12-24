# PowerShell Profile

Personal PowerShell 7 configuration with autoload scripts, aliases, completions, and utility functions.

## Quick Start

1. **Clone repository**: `git clone -b windows https://github.com/mklabs/dotfiles.git ~/Documents/PowerShell`
2. **Debug loading**: Set `$env:DEBUG_PWSH=1` to see load times for each script (optional)

## Structure

Scripts are automatically loaded via `Microsoft.PowerShell_profile.ps1`. To add new scripts, simply create a new `.ps1` file in the appropriate directory based on the desired loading time.

| Directory | Purpose |
|-----------|---------|
| `autoload/init/` | Initialization (prompt, modules, tools) |
| `autoload/completions/` | Tab completion definitions |
| `autoload/utils/` | Utility functions and shell integrations |
| `autoload/after/` | Post-initialization (aliases, settings) |

Workflow:

- Edit scripts in appropriate `autoload/` subdirectory
- Changes take effect on next shell startup or after sourcing

## Documentation

- [`docs/commands.md`](docs/commands.md) - full reference for commands, aliases, key bindings, tab completions, and dependencies. Render it with `dotfiles-command` (via `glow`) or print the compact list with `dotfiles-help` (`-c` groups by category).
- [`docs/keybindings.md`](docs/keybindings.md) - full PSReadLine key map: custom bindings plus the stock Emacs map.
- [`docs/lazygit.md`](docs/lazygit.md) - lazygit commit-message integration (`<c-g>`).

## Debugging

Set debug mode for load timing:

```powershell
$env:DEBUG_PWSH=1
```
