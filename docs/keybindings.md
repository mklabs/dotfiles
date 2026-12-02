# Key bindings

This profile runs PSReadLine in **Emacs** mode (`autoload/init/prompt.ps1`). Every binding below is a PSReadLine key handler: the customized ones are installed by the autoload scripts, the rest are PSReadLine's stock Emacs map.

Captured from PSReadLine 2.4.5 on PowerShell 7.6.10 (Windows). To list the live map in your shell:

```powershell
Get-PSReadLineKeyHandler -Bound | Sort-Object Key
Get-PSReadLineKeyHandler -Unbound            # keys still free
```

`Ctrl+Alt+?` opens the same list interactively.

> **Chord casing matters.** PSReadLine treats an uppercase letter in a chord as **Shift** (that is why `Alt+B` and `Alt+b` are different bindings). Use lowercase for plain `Ctrl`/`Alt` chords.

## Customized bindings

| Key | Action | Replaces | Defined in |
|-----|--------|----------|------------|
| `Ctrl+d` | Delete the character under the cursor, or exit the session when the line is empty | *(same as the Emacs default)* | `init/init.ps1` |
| `Ctrl+f` | PSFzf provider select: run fzf on the current token (files, directories, history, …) | `ForwardChar` | `init/prompt.ps1` |
| `Ctrl+r` | PSFzf reverse-history search through the PSReadLine history | `ReverseSearchHistory` | `init/prompt.ps1` |
| `Ctrl+t` | tv smart autocomplete for the current command line | `SwapCharacters` | `utils/tv.ps1` |
| `Ctrl+Alt+O` | Fuzzy-search opencode prompt history and replace the buffer with the selected prompt (`och`) | *(added — `Ctrl+O`, `Ctrl+Shift+O` and `Alt+O` stay untouched)* | `utils/opencode-history.ps1` |

Notes:

- The `och` handler is declared as `-Chord 'Ctrl+Alt+o'`; the lowercase `o` keeps Shift out of the chord (an uppercase letter would mean `Ctrl+Alt+Shift+O`). On layouts where AltGr maps to Ctrl+Alt, `AltGr+O` triggers it too.
- PSFzf's other defaults (`Alt+c` set-location, `Alt+a` history-argument search, `Tab` completion) are **not** active: those keys were already bound when the module loaded, and the profile only overrides the provider and reverse-history chords.

## Default Emacs bindings

Only bindings changed by this profile are listed above; everything below is the stock Emacs map, unchanged.

### Control

| Key | Function | What it does |
|-----|----------|--------------|
| `Ctrl+a` | BeginningOfLine | Move to the start of the line |
| `Ctrl+b` | BackwardChar | Move back one character |
| `Ctrl+c` | CopyOrCancelLine | Copy the selection, or cancel the current line |
| `Ctrl+e` | EndOfLine | Move to the end of the line |
| `Ctrl+g` | Abort | Abort the current operation (e.g. incremental search) |
| `Ctrl+h` | BackwardDeleteChar | Delete the character before the cursor |
| `Ctrl+k` | KillLine | Cut from the cursor to the end of the line |
| `Ctrl+l` | ClearScreen | Clear the screen and redraw the prompt |
| `Ctrl+m` | ValidateAndAcceptLine | Accept the line, or continue if a token is unclosed |
| `Ctrl+n` | NextHistory | Next history item |
| `Ctrl+o` | AcceptAndGetNext | Accept the line, then recall the next history item |
| `Ctrl+p` | PreviousHistory | Previous history item |
| `Ctrl+s` | ForwardSearchHistory | Incremental history search forward |
| `Ctrl+u` | BackwardKillInput | Cut from the cursor to the start of the line |
| `Ctrl+w` | UnixWordRubout | Cut the previous whitespace-delimited word |
| `Ctrl+y` | Yank | Paste from the kill ring |
| `Ctrl+_` | Undo | Undo the previous edit |
| `Ctrl+]` | CharacterSearch | Move to the next occurrence of a typed character |
| `Ctrl+@` | SetMark | Mark the cursor position |
| `Ctrl+Spacebar` | MenuComplete | Complete, or show a completion menu |

### Control + navigation and chords

| Key | Function | What it does |
|-----|----------|--------------|
| `Ctrl+Backspace` | BackwardDeleteChar | Delete the character before the cursor |
| `Ctrl+Home` | ScrollDisplayTop | Scroll the display to the top |
| `Ctrl+End` | ScrollDisplayToCursor | Scroll the display to the cursor |
| `Ctrl+PageUp` | ScrollDisplayUpLine | Scroll up one line |
| `Ctrl+PageDown` | ScrollDisplayDownLine | Scroll down one line |
| `Ctrl+Alt+?` | ShowKeyBindings | Show every key binding |
| `Ctrl+Alt+]` | CharacterSearchBackward | Move to the previous occurrence of a typed character |
| `Ctrl+Alt+y` | YankNthArg | Copy the first argument of the previous command |
| `Ctrl+x,Backspace` | BackwardKillInput | Cut from the cursor to the start of the line |
| `Ctrl+x,Ctrl+e` | ViEditVisually | Edit the line in `$env:VISUAL` / `$env:EDITOR` |
| `Ctrl+x,Ctrl+u` | Undo | Undo the previous edit |
| `Ctrl+x,Ctrl+x` | ExchangePointAndMark | Jump between the cursor and the mark |

### Meta (Alt)

| Key | Function | What it does |
|-----|----------|--------------|
| `Alt+b` | BackwardWord | Move to the start of the current/previous word |
| `Alt+f` | ForwardWord | Move to the end of the current/next word |
| `Alt+c` | CapitalizeWord | Capitalize the next word |
| `Alt+l` | DowncaseWord | Lowercase the next word |
| `Alt+u` | UpcaseWord | Uppercase the next word |
| `Alt+d` | KillWord | Cut to the end of the current/next word |
| `Alt+Backspace` | BackwardKillWord | Cut the current/previous word |
| `Alt+h` | ShowParameterHelp | Show help for the parameter at the cursor |
| `Alt+r` | RevertLine | Undo all edits on the line |
| `Alt+y` | YankPop | Replace the last yank with the next kill-ring entry |
| `Alt+.` | YankLastArg | Copy the last argument of the previous command |
| `Alt+_` | YankLastArg | Same as `Alt+.` |
| `Alt+<` | BeginningOfHistory | First history item |
| `Alt+>` | EndOfHistory | Last history item (current input) |
| `Alt+=` | PossibleCompletions | List completions without changing the input |
| `Alt+?` | WhatIsKey | Explain the next chord you press |
| `Alt+-` | DigitArgument | Start a numeric argument for the next command |
| `Alt+0` … `Alt+9` | DigitArgument | Accumulate a numeric argument |
| `Alt+a` | SelectCommandArgument | Visually select the command arguments |
| `Alt+B` | SelectBackwardWord | Extend the selection one word backward |
| `Alt+F` | SelectForwardWord | Extend the selection one word forward |

### Esc-prefixed (Meta aliases)

`Esc` followed by a key behaves like the matching `Alt` chord.

| Key | Function | What it does |
|-----|----------|--------------|
| `Esc,_` | YankLastArg | Last argument of the previous command |
| `Esc,.` | YankLastArg | Last argument of the previous command |
| `Esc,b` | BackwardWord | Move to the start of the current/previous word |
| `Esc,Backspace` | BackwardKillWord | Cut the current/previous word |
| `Esc,c` | CapitalizeWord | Capitalize the next word |
| `Esc,Ctrl+y` | YankNthArg | First argument of the previous command |
| `Esc,d` | KillWord | Cut to the end of the current/next word |
| `Esc,f` | ForwardWord | Move to the end of the current/next word |
| `Esc,l` | DowncaseWord | Lowercase the next word |
| `Esc,r` | RevertLine | Undo all edits on the line |
| `Esc,u` | UpcaseWord | Uppercase the next word |
| `Esc,y` | YankPop | Next kill-ring entry |

### Arrows, selection and editing keys

| Key | Function | What it does |
|-----|----------|--------------|
| `LeftArrow` | BackwardChar | Move back one character |
| `RightArrow` | ForwardChar | Move forward one character |
| `UpArrow` | PreviousHistory | Previous history item |
| `DownArrow` | NextHistory | Next history item |
| `Home` | BeginningOfLine | Move to the start of the line |
| `End` | EndOfLine | Move to the end of the line |
| `PageUp` | ScrollDisplayUp | Scroll up one screen |
| `PageDown` | ScrollDisplayDown | Scroll down one screen |
| `Shift+LeftArrow` | SelectBackwardChar | Extend the selection one character back |
| `Shift+RightArrow` | SelectForwardChar | Extend the selection one character forward |
| `Shift+Home` | SelectBackwardsLine | Extend the selection to the start of the line |
| `Shift+End` | SelectLine | Extend the selection to the end of the line |
| `Shift+Enter` | AddLine | Insert a newline without executing |
| `Delete` | DeleteChar | Delete the character under the cursor |
| `Backspace` | BackwardDeleteChar | Delete the character before the cursor |
| `Tab` | Complete | Complete, or extend to the common prefix |
| `Enter` | AcceptLine | Accept the line, or continue if a token is unclosed |

### Function keys and prediction

| Key | Function | What it does |
|-----|----------|--------------|
| `F1` | ShowCommandHelp | Show help for the command at the cursor |
| `F2` | SwitchPredictionView | Toggle between inline and list predictions |
| `F4` | ShowFullPredictionTooltip | Show the full tooltip of the selected list item |

## Prediction

`autoload/init/prompt.ps1` enables history-based predictions in list view, for interactive consoles only (skipped when output is redirected):

```powershell
Set-PSReadLineOption -PredictionSource History
Set-PSReadLineOption -PredictionViewStyle ListView
```

Type to filter the list, `F2` toggles inline/list, and `F4` opens the full tooltip.

## Adding a binding

- Put startup-level handlers in `autoload/init/` and function-backed handlers in `autoload/utils/` (utils load after init).
- Prefer `-Function` for built-in PSReadLine actions and `-ScriptBlock` for custom ones:
  ```powershell
  Set-PSReadLineKeyHandler -Chord 'Ctrl+t' -ScriptBlock { Invoke-TvSmartAutocomplete }
  ```
- Use lowercase letters unless you actually mean Shift (`Ctrl+o`, not `Ctrl+O`).
- Check the result with `Get-PSReadLineKeyHandler -Bound`.
- Update the **Key bindings** table in `docs/commands.md` and this page in the same change.
