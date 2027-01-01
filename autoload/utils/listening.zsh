# listening.zsh — list processes and their listening ports
#
# listening — Lists processes with their listening ports. By default restricts
#             to loopback addresses only (127.0.0.1 / ::1) — useful for spotting
#             dev-server style processes (node, etc.). With --all, lists ALL
#             listeners.
# pk        — fzf-select a listening process and kill it after a Y/n confirm.

_listening_rows() {
  local all="$1"

  lsof -nP -iTCP -sTCP:LISTEN -Fpcn 2>/dev/null | awk -v show_all="$all" '
    /^p/ { pid = substr($0, 2); next }
    /^c/ { comm = substr($0, 2); next }
    /^n/ {
      name = substr($0, 2)
      idx = match(name, /:[^:]*$/)
      if (idx == 0) next
      port = substr(name, idx + 1)
      host = substr(name, 1, idx - 1)
      gsub(/^\[|\]$/, "", host)
      if (host == "*" || host == "") host = "*"
      if (!show_all && host != "127.0.0.1" && host != "::1") next
      key = port SUBSEP host SUBSEP pid SUBSEP comm
      if (seen[key]++) next
      printf "%s\t%s\t%s\t%s\n", port, host, pid, comm
    }
  ' | sort -t $'\t' -k4,4 -k1,1n
}

_listening_usage() {
  cat <<'EOF'
Usage: listening [--all]

Lists processes with listening TCP ports. By default only loopback listeners
(127.0.0.1 / ::1) are shown. Use --all to show every listener.
EOF
}

listening() {
  local all=0

  while (( $# )); do
    case "$1" in
      -a|--all) all=1 ;;
      -h|--help) _listening_usage; return 0 ;;
      *) echo "listening: unknown argument: $1" >&2; return 1 ;;
    esac
    shift
  done

  local rows
  rows=$(_listening_rows "$all")
  if [[ -z "$rows" ]]; then
    echo "No listening processes found." >&2
    return 0
  fi

  printf '%-6s %-16s %-8s %s\n' PORT ADDRESS PID PROCESS
  printf '%s\n' "$rows" | while IFS=$'\t' read -r port host pid proc; do
    printf '%-6s %-16s %-8s %s\n' "$port" "$host" "$pid" "$proc"
  done
}

pk() {
  local all=0

  while (( $# )); do
    case "$1" in
      -a|--all) all=1 ;;
      -h|--help) _listening_usage; return 0 ;;
      *) echo "pk: unknown argument: $1" >&2; return 1 ;;
    esac
    shift
  done

  if (( ! $+commands[fzf] )); then
    echo "fzf is required for pk" >&2
    return 1
  fi

  local rows
  rows=$(_listening_rows "$all")
  if [[ -z "$rows" ]]; then
    echo "No listening processes found." >&2
    return 1
  fi

  local -A map
  local -a lines
  local line port host pid proc
  while IFS=$'\t' read -r port host pid proc; do
    line=$(printf '%-6s %-16s %-8s %s' "$port" "$host" "$pid" "$proc")
    lines+=("$line")
    map[$line]="$port"$'\t'"$host"$'\t'"$pid"$'\t'"$proc"
  done <<< "$rows"

  local selected
  selected=$(printf '%s\n' "${lines[@]}" | fzf --layout=reverse --border --height=40% --inline-info --header='Port   Address          PID      Process')
  [[ -n "$selected" ]] || return 0

  local row="${map[$selected]}"
  IFS=$'\t' read -r port host pid proc <<< "$row"

  local answer
  printf 'Kill %s (PID %s, port %s)? [Y/n] ' "$proc" "$pid" "$port"
  read -r answer
  if [[ "$answer" =~ ^[nN]$ ]]; then
    return 0
  fi

  if kill "$pid" 2>/dev/null; then
    echo "Killed $proc (PID $pid)."
  else
    echo "Failed to kill $proc (PID $pid)." >&2
    return 1
  fi
}
