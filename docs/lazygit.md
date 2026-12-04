# Lazygit integration

Pressing `<c-g>` in lazygit's Files panel generates a commit message with `cm` and opens git's editor pre-filled. Save to commit, `:q!` to abort.

## Why an external editor

Lazygit 0.44.x has no hook to set the text of its internal commit message panel, and no `commit.template` support. Custom commands can still run arbitrary shell commands, so this integration generates the message and hands it to `git commit --edit --file`, which opens `$EDITOR` (or `core.editor`) with the message already in place.

## Setup

`lazygit-cm` is defined in `autoload/utils/lazygit.ps1` and is available in every PowerShell session. Add this to `%LOCALAPPDATA%\lazygit\config.yml`:

```yaml
customCommands:
  - key: '<c-g>'
    context: 'files'
    description: 'Commit with cm-generated message'
    command: >-
      pwsh -NoProfile -Command ". (Join-Path (Split-Path $PROFILE) 'autoload\utils\lazygit.ps1'); lazygit-cm"
    subprocess: true
```

- `subprocess: true` hands the terminal to the command so the editor can run. Newer lazygit versions spell this `output: terminal`.
- Do not use `%VAR%` in lazygit custom commands on Windows: lazygit escapes `%` to `^%` before `cmd /c`, so `%USERPROFILE%` never expands. Use PowerShell variables (`$PROFILE`, `$env:USERPROFILE`) instead.
- The command runs `pwsh -NoProfile`, so it dot-sources `lazygit.ps1`; `lazygit-cm` loads `opencode.ps1` itself when `cm` is not already defined.

## Behavior

- Only staged changes are used. If nothing is staged, the function prints a warning and returns without opening the editor.
- `cm` prefers staged changes and falls back to unstaged, but `git commit` only sees the index, hence the guard.
- Pre-commit hooks run as usual.
- The temporary message file is removed even when the commit fails or the editor aborts.

## Requirements

- `cm` works in a non-interactive PowerShell (`opencode` on PATH).
- `$EDITOR` or `git config core.editor` points at an editor (`nvim` in this setup).

## Upgrading lazygit

From versions after 0.44.x, replace `subprocess: true` with `output: terminal`. The rest is unchanged.
