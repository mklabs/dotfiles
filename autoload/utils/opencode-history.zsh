# opencode-history.zsh — search opencode prompt history with fzf
#
# OpenCode stores the TUI prompt input history (up/down arrow) as JSONL in:
#
#   ~/.local/state/opencode/prompt-history.jsonl
#   ($XDG_STATE_HOME/opencode/prompt-history.jsonl when XDG_STATE_HOME is set)
#
# Each line is one JSON object. Since OpenCode V2 the shape is:
#
#   { "text": "...", "files": [...], "agents": [...], "skills": [...],
#     "pasted": [...], "mode": "normal|shell" }
#
# V1 used "input" instead of "text"; both are accepted. Prompts may contain
# newlines, so entries are fed to fzf NUL-delimited (--read0) to keep each
# prompt a single item. Newest entries come first and duplicates are dropped.
#
# Functions:
#
# och   — Standalone: fuzzy-search past opencode prompts with fzf and print the
#         selected prompt to stdout. `--copy` copies it to the clipboard.
#         `--query <text>` seeds the fzf query. `--no-shell` hides shell-mode
#         entries.
#
# The zle widget replaces the current input with the selected prompt and is
# bound to Ctrl+X Ctrl+O.

_och_history_path() {
  local candidate
  local -a candidates
  if [[ -n "$XDG_STATE_HOME" ]]; then
    candidates+=("$XDG_STATE_HOME/opencode/prompt-history.jsonl")
  fi
  candidates+=("$HOME/.local/state/opencode/prompt-history.jsonl")

  for candidate in "${candidates[@]}"; do
    if [[ -f "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

_och_entries() {
  local no_shell="$1"
  local history_file
  history_file=$(_och_history_path) || return 1

  jq -R -s -j --argjson no_shell "$no_shell" '
    split("\n")
    | map(fromjson? // empty)
    | map(select((.text // .input // "") | test("\\S")))
    | map({text: (.text // .input), mode: (.mode // "normal")})
    | reverse
    | reduce .[] as $e ({seen: {}, out: []};
        if .seen[$e.text] then .
        else .seen[$e.text] = true | .out += [$e]
        end)
    | .out[]
    | select(if $no_shell == 1 then .mode != "shell" else true end)
    | .text + "\u0000"
  ' "$history_file"
}

_och_select() {
  local query="$1"
  local no_shell="$2"
  local -a entries
  local entry

  while IFS= read -r -d '' entry; do
    entries+=("$entry")
  done < <(_och_entries "$no_shell")

  (( ${#entries[@]} )) || return 1

  local -a fzf_args
  fzf_args=(
    --read0
    --no-multi-line
    --layout=reverse
    --border
    --height=40%
    --inline-info
    --bind=ctrl-r:toggle-sort
  )
  if [[ -n "$query" ]]; then
    fzf_args+=(--query "$query")
  fi

  printf '%s\0' "${entries[@]}" | fzf "${fzf_args[@]}"
}

_och_widget() {
  emulate -L zsh
  zle -I

  if (( $+functions[_disable_bracketed_paste] )); then
    _disable_bracketed_paste
  fi

  local selected
  selected=$(_och_select "$LBUFFER" 0)

  zle reset-prompt
  if [[ -n "$selected" ]]; then
    RBUFFER=""
    LBUFFER="$selected"
  fi

  if (( $+functions[_enable_bracketed_paste] )); then
    _enable_bracketed_paste
  fi
}

_och_usage() {
  cat <<'EOF'
och - fuzzy-search opencode prompt history with fzf

Usage: och [--query <text>] [--copy] [--no-shell] [--help]

  (no flags)        pick a prompt with fzf and print it
  --query <text>    seed the fzf query
  --copy, -c        copy the selection to the clipboard instead of printing it
  --no-shell        hide shell-mode entries (started with '!')
  --help, -h        show this help

Multi-line prompts are printed whole. Ctrl+X Ctrl+O in the prompt runs the
same picker and replaces the current input.
EOF
}

och() {
  local query="" copy=0 no_shell=0

  while (( $# )); do
    case "$1" in
      --query)
        shift
        if [[ -z "$1" ]]; then
          echo "och: --query requires a value" >&2
          return 1
        fi
        query="$1"
        ;;
      --query=*)
        query="${1#--query=}"
        ;;
      -c|--copy)
        copy=1
        ;;
      --no-shell)
        no_shell=1
        ;;
      -h|--help)
        _och_usage
        return 0
        ;;
      *)
        echo "och: unknown argument: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  if ! _och_history_path >/dev/null; then
    echo "No opencode prompt history found." >&2
    return 1
  fi

  local selected
  selected=$(_och_select "$query" "$no_shell")
  if [[ -z "$selected" ]]; then
    return 0
  fi

  if (( copy )); then
    printf '%s' "$selected" | pbcopy
    echo "Copied to clipboard:" >&2
  fi

  printf '%s\n' "$selected"
}

zle -N och-history _och_widget
bindkey '^X^O' och-history
