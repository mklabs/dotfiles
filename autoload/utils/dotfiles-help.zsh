# dotfiles-command — render docs/commands.md via glow
# dotfiles-help — compact command list parsed from docs/commands.md
# https://github.com/charmbracelet/glow

_dotfiles_commands_doc() {
  local script="${functions_source[dotfiles-help]:A}"
  print -r -- "${script:h:h:h}/docs/commands.md"
}

dotfiles-command() {
  local doc
  doc=$(_dotfiles_commands_doc)
  if [[ ! -f "$doc" ]]; then
    echo "Command reference not found: $doc" >&2
    return 1
  fi
  glow "$doc"
}

dotfiles-help() {
  local category=0

  while (( $# )); do
    case "$1" in
      -c|--category) category=1 ;;
      -h|--help)
        echo "Usage: dotfiles-help [-c]"
        echo "  -c, --category  group commands by section"
        return 0
        ;;
      *)
        echo "dotfiles-help: unknown argument: $1" >&2
        return 1
        ;;
    esac
    shift
  done

  local doc
  doc=$(_dotfiles_commands_doc)
  if [[ ! -f "$doc" ]]; then
    echo "Command reference not found: $doc" >&2
    return 1
  fi

  awk -v category="$category" '
    function trim(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      return s
    }
    /^##[ \t]+/ {
      section = trim(substr($0, 3))
      kind = ""
      next
    }
    /^[ \t]*\|/ {
      line = $0
      gsub(/\\\|/, "\001", line)
      n = split(line, cells, "|")
      if (n < 3) next
      m = 0
      for (i = 2; i <= n - 1; i++) {
        m++
        c[m] = trim(cells[i])
        gsub(/\001/, "|", c[m])
        gsub(/`/, "", c[m])
        gsub(/\*/, "", c[m])
      }
      if (m < 2) next
      if (c[1] ~ /^-+$/) next
      if (c[1] == "Command" || c[1] == "Alias" || c[1] == "Binding") {
        kind = c[2]
        next
      }
      if (kind != "Description" && kind != "Target") next
      desc = (kind == "Target") ? "alias for " c[2] : c[2]
      count++
      names[count] = c[1]
      descs[count] = desc
      sections[count] = section
    }
    END {
      maxlen = 0
      for (i = 1; i <= count; i++) {
        if (length(names[i]) > maxlen) maxlen = length(names[i])
      }
      if (maxlen > 28) maxlen = 28
      pad = maxlen + 3
      print "Usage: dotfiles-help [-c]   (full docs: dotfiles-command)"
      print ""
      if (category) {
        current = ""
        first = 1
        for (i = 1; i <= count; i++) {
          if (sections[i] != current) {
            current = sections[i]
            if (!first) print ""
            first = 0
            print current
          }
          printf "  %-*s %s\n", pad, names[i], descs[i]
        }
      } else {
        print "Commands:"
        print ""
        for (i = 1; i <= count; i++) {
          split(names[i], parts, /[ \t]+/)
          key = tolower(parts[1])
          if (seen[key]++) continue
          printf "  %-*s %s\n", pad, names[i], descs[i]
        }
      }
    }
  ' "$doc"
}
