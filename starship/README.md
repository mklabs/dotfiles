# Starship

Each TOML file is a complete Starship config. `autoload/init/prompt.ps1` sets
`STARSHIP_CONFIG` to the flavor named in `starship/default` (initially
`pill-right.toml`) when it is unset.

- `right.toml` - right-aligned clock with a dotted leader (`$fill`)
- `pill.toml` - rounded pill badge clock, inline at end of first line
- `pill-right.toml` - rounded pill badge clock right-aligned with blank fill (no dots)
- `minimal.toml` - plain `HH:MM` in dimmed cyan, inline at end of first line

## Switch flavors

Use the `starship-flavor` helper:

```powershell
starship-flavor                  # list flavors, mark active and default
starship-flavor right            # switch current shell
starship-flavor -i               # pick with fzf
starship-flavor --save minimal   # switch and save default for new shells
starship-flavor -i --save        # pick and save default
```

```zsh
starship-flavor
starship-flavor right
starship-flavor -i
starship-flavor --save minimal
starship-flavor -i --save
```

Switching updates `STARSHIP_CONFIG` for the current shell immediately. The
saved default is stored in `starship/default`; commit that file to share it
between machines. You can still override manually:

```powershell
$env:STARSHIP_CONFIG = "$HOME\Documents\PowerShell\starship\pill.toml"
```

```zsh
export STARSHIP_CONFIG="$HOME/.dotfiles/starship/pill.toml"
```

The four flavor files are standalone copies, so update shared non-clock
settings in all four.

## Hostname aliases

`[hostname.aliases]` maps the machine hostname (the part before the first dot
from `hostname`) to a short label. Add each Mac's hostname to its alias:
`<macbook-hostname> = "macbook"`, `<macmini-hostname> = "macmini"`,
`<macstudio-hostname> = "macstudio"`.
