# XDG base directories
# Many CLI tools default to ~/Library/Application Support on macOS; point them
# at ~/.config so configs live in one predictable place.
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
