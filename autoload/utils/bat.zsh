# cat wrapper using bat
# https://github.com/sharkdp/bat
#
# Plain output, no line numbers or decorations, so it stays pipe-friendly.

if (( $+commands[bat] )); then
  cat() {
    bat -pp -- "$@"
  }
fi
