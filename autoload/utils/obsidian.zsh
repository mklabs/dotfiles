# obsidian.zsh — copy files from the Obsidian vault with fuzzy find
#
# ocp <destination> — fzf-select one or more files from the active Obsidian
#                     vault and copy them to <destination> (like unix cp).
#
# Requires the Obsidian CLI (`obsidian vault info=path` / `obsidian files`),
# fzf, and bat for the markdown preview.

ocp() {
  local dest="${1:-}"

  if [[ -z "$dest" ]]; then
    echo "Usage: ocp <destination>" >&2
    return 1
  fi

  if (( ! $+commands[obsidian] )); then
    echo "obsidian CLI is required for ocp" >&2
    return 1
  fi

  if (( ! $+commands[fzf] )); then
    echo "fzf is required for ocp" >&2
    return 1
  fi

  local vault_root
  vault_root=$(obsidian vault info=path 2>/dev/null)
  if [[ -z "$vault_root" || ! -d "$vault_root" ]]; then
    echo "Could not determine vault path. Is Obsidian running?" >&2
    return 1
  fi

  local raw_files
  raw_files=$(obsidian files 2>/dev/null)
  if [[ -z "$raw_files" ]]; then
    echo "No files found in the Obsidian vault." >&2
    return 1
  fi

  local -a files
  files=("${(@f)raw_files}")
  files=("${(@)files:#}")

  local selected
  selected=$(
    printf '%s\n' "${files[@]}" |
      OC_VAULT_ROOT="$vault_root" fzf -m \
        --layout=reverse --border --height=40% \
        --preview 'bat --language md --style=plain --color=always --theme=Nord -- "$OC_VAULT_ROOT"/{}' \
        --preview-window=right:60%
  )
  [[ -n "$selected" ]] || return 0

  local -a selected_files
  selected_files=("${(@f)selected}")
  selected_files=("${(@)selected_files:#}")

  if [[ -d "$dest" ]]; then
    local file source
    for file in "${selected_files[@]}"; do
      source="$vault_root/$file"
      if [[ ! -f "$source" ]]; then
        echo "Source file not found: $source" >&2
        continue
      fi
      cp -- "$source" "$dest/"
    done
    return 0
  fi

  if (( ${#selected_files[@]} > 1 )); then
    echo "Destination is not a directory. Only copying the first selected file. (${#selected_files[@]} files were selected)" >&2
  fi

  local source="$vault_root/${selected_files[1]}"
  if [[ ! -f "$source" ]]; then
    echo "Source file not found: $source" >&2
    return 1
  fi

  local dest_dir
  dest_dir=$(dirname -- "$dest")
  if [[ -n "$dest_dir" && ! -d "$dest_dir" ]]; then
    mkdir -p -- "$dest_dir" || return 1
  fi

  cp -- "$source" "$dest"
}
