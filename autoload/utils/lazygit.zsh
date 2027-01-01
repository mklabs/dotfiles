# lazygit.zsh — lazygit integration helpers
#
# lazygit-cm — Generate a commit message with `cm`, then open git's editor
#              pre-filled. Backs lazygit's <c-g> custom command (see
#              docs/lazygit.md). Requires staged changes: git commit only
#              commits the index. The editor comes from core.editor / $EDITOR.

lazygit-cm() {
  if (( ! $+functions[cm] )); then
    local here="${functions_source[lazygit-cm]:A:h}"
    source "$here/opencode.zsh"
  fi

  if [[ -z "$(git diff --cached --name-only)" ]]; then
    echo "No staged changes. Stage files in lazygit first." >&2
    return 0
  fi

  local message
  message=$(cm) || return $?
  if [[ -z "$message" ]]; then
    echo "cm returned no message." >&2
    return 0
  fi

  local file
  file=$(mktemp "${TMPDIR:-/tmp}/lazygit-cm.XXXXXX") || return 1

  {
    printf '%s\n' "$message" > "$file"
    git commit --edit --file "$file"
  } always {
    rm -f -- "$file"
  }
}
