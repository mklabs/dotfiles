# Key bindings

This profile runs zsh with its default **Emacs** keymap plus the zle widgets below. Custom bindings are installed by the autoload scripts; everything else is stock zsh/zle or comes from fzf's shell integration.

Inspect the live map with:

```zsh
bindkey -M emacs        # current emacs-mode bindings
bindkey -M emacs '^X^O' # show one binding's widget
```

## Customized bindings

| Key | Widget | Action | Defined in |
|-----|--------|--------|------------|
| `Ctrl+T` | `tv-smart-autocomplete` | Television smart autocomplete for the current command line (overrides fzf's `Ctrl+T`) | `utils/tv.zsh` |
| `Ctrl+R` | `tv-shell-history` | Television shell history search (overrides fzf's `Ctrl+R`) | `utils/tv.zsh` |
| `Ctrl+X Ctrl+O` | `och-history` | Fuzzy-search opencode prompt history and replace the buffer with the selected prompt (`och`) | `utils/opencode-history.zsh` |

## Notes

- `Ctrl+X Ctrl+O` is sent as `^X^O`; `Ctrl+O` alone stays zsh's stock `accept-line-and-next-line`.
- The opencode history widget uses the current input as the initial fzf query, fzf runs in a 40% inline-style panel, and the selected prompt is inserted into the buffer without executing it.
- fzf's shell completion bindings are sourced from Homebrew in `init/prompt.zsh`; `tv.zsh` loads after `init` and rebinds `Ctrl+T` and `Ctrl+R`.
- `och` is also available as a standalone command (`och --help`).
