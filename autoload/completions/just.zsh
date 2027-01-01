# just completions
# https://just.systems

if (( $+commands[just] )); then
  eval "$(just --completions zsh)"
fi
