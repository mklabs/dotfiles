# Neovim variants
# Launch nvim with a different NVIM_APPNAME without leaking it into the session.

nvapp() {
  local name="$1"
  shift

  if [[ -z "$name" ]]; then
    echo "usage: nvapp <name> [nvim args...]" >&2
    return 1
  fi

  NVIM_APPNAME="$name" nvim "$@"
}

nvc() {
  nvapp nvim.custom "$@"
}

nvk() {
  nvapp nvim.kickstart "$@"
}

nvl() {
  nvapp nvim.lazy "$@"
}

nva() {
  nvapp nvim.advent "$@"
}

nvmk() {
  nvapp nvim.mklabs-advent "$@"
}

nvr() {
  nvapp nvim.rust "$@"
}
