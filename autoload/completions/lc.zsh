#compdef lc
# zsh completion for the lc command (autoload/utils/llama.cpp.zsh)

_lc() {
  local -a cmds profiles

  cmds=(
    'use:start a profile (main or subagent)'
    'status:show the loaded model and counters'
    'stop:stop the server on $LLAMA_PORT'
    'bench:pp512/tg128 across cached quants'
    'help:general help, or one command help'
  )
  profiles=(
    'main:Qwen3.8-Flash-Next (3 slots, 384K pool)'
    'subagent:Qwen3.6-35B-A3B (4 slots, 512K pool)'
  )

  if (( CURRENT == 2 )); then
    if [[ $PREFIX == -* ]]; then
      _values 'option' '-h[show help]' '--help[show help]'
    else
      _describe -t commands 'lc command' cmds
    fi
    return
  fi

  case "${words[2]}" in
    use)
      if (( CURRENT == 3 )); then
        _describe -t profiles 'profile' profiles
      elif [[ $PREFIX == -* ]]; then
        _values 'option' '-h[show help for this profile]' '--help[show help for this profile]'
      else
        _files
      fi
      ;;
    help)
      _describe -t commands 'command' cmds
      ;;
    status|stop|bench)
      _values 'option' '-h[show help]' '--help[show help]'
      ;;
    *)
      _files
      ;;
  esac
}

compdef _lc lc
