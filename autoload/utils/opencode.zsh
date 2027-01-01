# opencode.zsh — AI-powered commit message helpers
#
# Thin wrappers around the `opencode` CLI: ask an agent to write a commit
# message for the current git changes.
#
# Functions:
#
# cm [-c|--copy]  — Commit message on stdout only (subject + optional body),
#                   for staged changes (unstaged if nothing is staged). Pipe it
#                   with `cm | pbcopy`. `-c` copies via pbcopy as well.
#
# cmr [-c|--copy] — Same as cm, but the agent reviews the changes first.
#
# cmtui           — Prefill the interactive TUI with a commit-message prompt
#                   (`opencode --prompt`); nothing is committed for you.
#
# cmtuir          — Same as cmtui, but prefixed with /review.
#
# Model           — cm/cmr run headless on opencode/deepseek-v4.1-flash-free;
#                   set $OC_COMMIT_MODEL to override. cmtui/cmtuir use the
#                   configured default model.
#
# oc-help         — Print this header via bat.
#
# `opencode run --format json` streams events as JSON lines, so only the final
# assistant message reaches stdout.

oc-commit-message() {
  local review="$1"
  local model="${OC_COMMIT_MODEL:-opencode/deepseek-v4.1-flash-free}"
  local prompt

  if [[ "$review" == "1" ]]; then
    prompt="/review Review the staged changes, then write a git commit message. Output only the commit message: one concise subject line, then an optional short body describing the most important changes."
  else
    prompt="Write a git commit message for the staged changes in this repository. Inspect git diff --staged with your tools; if nothing is staged, inspect git diff. Output only the commit message: one concise subject line, then an optional short body describing the most important changes."
  fi

  prompt+=" Use conventional-commit style when it fits. Do not hard-wrap lines. Never use em dashes. No code fences, no quotes, no preamble, no explanation."

  echo "Running: opencode run --format json --agent plan --archived --model $model" >&2

  local events
  events=$(opencode run --format json --agent plan --archived --model "$model" "$prompt") || {
    local rc=$?
    echo "opencode failed (exit $rc)" >&2
    return "$rc"
  }

  local last_id raw message
  last_id=$(printf '%s\n' "$events" | jq -r 'select(.type == "step_finish") | .part.messageID // empty' | tail -n 1)

  if [[ -n "$last_id" ]]; then
    raw=$(printf '%s\n' "$events" | jq -r --arg id "$last_id" 'select(.type == "text" and .part.messageID == $id) | .part.text // empty')
  else
    raw=$(printf '%s\n' "$events" | jq -r 'select(.type == "text") | .part.text // empty')
  fi

  if [[ -z "${raw//[[:space:]]/}" ]]; then
    echo "No commit message returned." >&2
    return 1
  fi

  message="$raw"
  message="${message#"${message%%[![:space:]]*}"}"
  message="${message%"${message##*[![:space:]]}"}"
  message=$(printf '%s\n' "$message" | sed -E '1{/^```[^[:space:]]*[[:space:]]*$/d;}; ${/^```[[:space:]]*$/d;}')
  message="${message#"${message%%[![:space:]]*}"}"
  message="${message%"${message##*[![:space:]]}"}"

  printf '%s\n' "$message"
}

cm() {
  local copy=0
  while (( $# )); do
    case "$1" in
      -c|--copy) copy=1 ;;
      -h|--help)
        echo "usage: cm [-c|--copy]"
        return 0
        ;;
      *)
        echo "cm: unknown argument: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  local message
  message=$(oc-commit-message 0) || return $?

  if (( copy )); then
    printf '%s' "$message" | pbcopy
    echo "Copied commit message to clipboard" >&2
  fi

  printf '%s\n' "$message"
}

cmr() {
  local copy=0
  while (( $# )); do
    case "$1" in
      -c|--copy) copy=1 ;;
      -h|--help)
        echo "usage: cmr [-c|--copy]"
        return 0
        ;;
      *)
        echo "cmr: unknown argument: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  local message
  message=$(oc-commit-message 1) || return $?

  if (( copy )); then
    printf '%s' "$message" | pbcopy
    echo "Copied commit message to clipboard" >&2
  fi

  printf '%s\n' "$message"
}

cmtui() {
  local prompt="Suggest a commit message for the git staged changes (or unstaged if no staged changes). Concise commit message with small commit body describing the most important changes. No line break folding in bullet lists or body description."

  echo "Running: opencode --prompt \"$prompt\"" >&2
  opencode --prompt "$prompt"
}

cmtuir() {
  local prompt="/review Review and suggest a commit message for the git staged changes. Concise commit message with small commit body describing the most important changes. No line break folding in bullet lists or body description."

  echo "Running: opencode --prompt \"$prompt\"" >&2
  opencode --prompt "$prompt"
}

oc-help() {
  bat "${functions_source[oc-help]}" -r :26
}
