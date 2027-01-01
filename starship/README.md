# Starship

Each TOML file is a complete Starship config. `autoload/init/prompt.ps1` sets
`STARSHIP_CONFIG` to `right.toml` when it is unset.

- `right.toml` - right-aligned clock with a dotted leader (`$fill`)
- `pill.toml` - rounded pill badge clock, inline at end of first line
- `pill-right.toml` - rounded pill badge clock right-aligned with blank fill (no dots)
- `minimal.toml` - plain `HH:MM` in dimmed cyan, inline at end of first line

## Switch for the current shell

PowerShell (Windows):

```powershell
$env:STARSHIP_CONFIG = "$HOME\Documents\PowerShell\starship\pill.toml"
```

zsh (macOS):

```zsh
export STARSHIP_CONFIG="$HOME/.dotfiles/starship/pill.toml"
```

Use `pill-right.toml`, `minimal.toml`, or `right.toml` for the others. Reset to the default:

```powershell
Remove-Item Env:STARSHIP_CONFIG
```

```zsh
unset STARSHIP_CONFIG
```

To make a different flavor the default, change the filename in
`autoload/init/prompt.ps1` or `autoload/init/prompt.zsh`, or set
`STARSHIP_CONFIG` before the profile loads. The four files are standalone
copies, so update shared non-clock settings in all four.

## Hostname aliases

`[hostname.aliases]` maps the machine hostname (the part before the first dot
from `hostname`) to a short label. Add each Mac's hostname to its alias:
`<macbook-hostname> = "macbook"`, `<macmini-hostname> = "macmini"`,
`<macstudio-hostname> = "macstudio"`.
