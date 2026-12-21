# Keep native text selection connected to the system clipboard on every launch.
# The Python launcher calls the real executable directly, so this cannot recurse.
elinks() {
  python3 "$HOME/.config/elinks/clipboard" open "$@"
}

e() {
  "$EDITOR" "$@"
}

ttymap() {
  local binary
  binary="$(mise which ttymap)" || return
  TTYMAP_RUNTIME="${TTYMAP_RUNTIME:-${binary:h}/runtime}" "$binary" "$@"
}

if (( $+commands[pandoc] )); then
  catmd() {
    local pager=true
    local args=()

    for arg in "$@"; do
      if [[ "$arg" == "-pp" ]]; then
        pager=false
      else
        args+=("$arg")
      fi
    done

    if $pager; then
      pandoc -i "${args[1]}" -w ansi | less -R
    else
      pandoc -i "${args[1]}" -w ansi
    fi
  }
fi

# Yazi with directory change on exit
x() {
  local tmp cwd target

  tmp="$(mktemp -t "yazi-cwd.XXXXXX")" || return 1

  if (( $# > 0 )); then
    target="${~*}"
    if [[ ! -d $target ]]; then
      target="$(z -e -- "$@")" || target="${~*}"
    fi
  fi

  [[ -n $TMUX ]] && tmux unbind -n "M-["
  yazi ${target:+"$target"} --cwd-file="$tmp"
  [[ -n $TMUX ]] && tmux bind -n "M-[" previous-window

  [[ -s $tmp ]] && cwd="$(<"$tmp")" && [[ $cwd != "$PWD" ]] && builtin cd -- "$cwd"

  rm -f -- "$tmp"
}

# VisiData pip wrapper
vdpip() {
  if (( ! $+commands[visidata] )); then
    echo "Visidata not found."
    return 1
  fi

  local vdp_python
  if [[ -n "$BREW_PREFIX" ]]; then
    vdp_python="$BREW_PREFIX/opt/visidata/libexec/bin/python3"
  else
    vdp_python="$(command -v visidata | xargs dirname)/../libexec/bin/python3"
  fi

  if [[ ! -x "$vdp_python" ]]; then
    echo "Embedded Python not found at: $vdp_python"
    return 1
  fi

  "$vdp_python" -m pip "$@"
}

fuck() {
  unfunction fuck
  eval $(thefuck --alias)
  fuck "$@"
}

# FZF a word inside all in the current path
rg-fzf() {
  RG_PREFIX="rg --files-with-matches --smart-case"

  # Expand path(s) or default to current directory
  local search_paths
  if [[ $# -eq 0 ]]; then
    search_paths="."
  else
    # Expand all arguments (globs get expanded by the shell before we see them)
    search_paths=$(printf "'%s' " "$@")
  fi

  local out
  out=$(
    FZF_DEFAULT_COMMAND="$RG_PREFIX '' $search_paths" \
      fzf --ansi \
      --sort \
      --phony \
      --bind "change:reload:$RG_PREFIX {q} $search_paths" \
      --preview="[[ ! -z {} ]] && rg --pretty --context 5 {q} {}" \
      --preview-window="70%:wrap" \
      --print-query
  )

  local query=$(echo "$out" | head -n 1)
  [ -z "$query" ] && return

  local files=$(echo "$out" | tail -n +2)

  if [[ -z "$files" ]]; then
    rg --line-number "$query" $search_paths
  else
    echo "$files" | xargs rg --line-number --with-filename "$query"
  fi
}

# Aliases
override_aliases() {
  alias g="lazygit"
  alias y="yadm enter lazygit"
  alias ll='ls -la --total-size'
  alias la='ls -a'
}
override_aliases

alias vim="nvim"
(( $+commands[bat] )) && alias cat="bat"

if (( $+commands[lez] )); then
  alias ls='lez --header --group-directories-first --git --icons=auto --color-scale=all'
  alias ldot='ls -ldh .*'
  alias lD='ls -lDh'
  alias lDD='ls -lDah'
  alias lsd='ls -d'
  alias lsdl='ls -dlh'
  alias lS='ls -lh -ssize'
  alias lT='ls -lh -snewest'
  alias lt='ls --tree'
fi

alias rmi='rm -rf -Iv'
alias d="lazydocker"
(( $+commands[zellij] )) && alias zj="zellij"
alias watch="viddy -d -n 1 --shell zsh"
(( $+commands[lynx] )) && alias lynx="lynx -cfg=$HOME/.config/lynx/lynx.cfg -lss=$HOME/.config/lynx/lynx.lss"
