# Lazygit integration

Pressing `<c-g>` in lazygit's Files panel generates a commit message with `cm` and opens git's editor pre-filled. Save to commit, `:q!` to abort.

## Why an external editor

Lazygit 0.44.x has no hook to set the text of its internal commit message panel, and no `commit.template` support. Custom commands can still run arbitrary shell commands, so this integration generates the message and hands it to `git commit --edit --file`, which opens `$EDITOR` (or `core.editor`) with the message already in place.

## Setup

`lazygit-cm` is defined in `autoload/utils/lazygit.zsh` and is available in every interactive zsh session. The profile exports `XDG_CONFIG_HOME="$HOME/.config"` (`autoload/init/xdg.zsh`), so lazygit reads its config from `~/.config/lazygit/config.yml` (confirm with `lazygit --print-config-dir`; without `XDG_CONFIG_HOME` macOS defaults to `~/Library/Application Support/lazygit/config.yml`). Add this to `config.yml`:

```yaml
customCommands:
  - key: '<c-g>'
    context: 'files'
    description: 'Commit with cm-generated message'
    command: >-
      zsh -lc '. ~/.dotfiles/autoload/utils/opencode.zsh; . ~/.dotfiles/autoload/utils/lazygit.zsh; lazygit-cm'
    subprocess: true
```

- `subprocess: true` hands the terminal to the command so the editor can run. Newer lazygit versions spell this `output: terminal`.
- The command runs a non-interactive `zsh`, so it explicitly sources `opencode.zsh` and `lazygit.zsh`; `lazygit-cm` also loads `opencode.zsh` itself when `cm` is not already defined.

## Behavior

- Only staged changes are used. If nothing is staged, the function prints a warning and returns without opening the editor.
- `cm` prefers staged changes and falls back to unstaged, but `git commit` only sees the index, hence the guard.
- Pre-commit hooks run as usual.
- The temporary message file is removed even when the commit fails or the editor aborts.

## Requirements

- `cm` works in a non-interactive zsh (`opencode` on PATH).
- `$EDITOR` or `git config core.editor` points at an editor (`nvim` in this setup).

## Upgrading lazygit

From versions after 0.44.x, replace `subprocess: true` with `output: terminal`. The rest is unchanged.
