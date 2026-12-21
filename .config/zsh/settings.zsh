zstyle ':omz:plugins:alias-finder' autoload yes
zstyle ':omz:plugins:alias-finder' exact yes
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' menu no
zstyle ':completion:*:mise:*' sort false
zstyle ':fzf-tab:*' fzf-flags --height=30%
zstyle ':fzf-tab:complete:(cd|lez|cat|bat):*' fzf-preview '
  if [[ -d $realpath ]]; then
    lez -1 --color=always --icons -- "$realpath"
  elif [[ ${realpath:l} == *.md || ${realpath:l} == *.markdown ]]; then
    leaf --inline "ansi:${FZF_PREVIEW_COLUMNS:-80}" -- "$realpath" ||
      bat --color=always --style=plain --line-range=:250 -- "$realpath"
  else
    bat --color=always --style=plain --line-range=:250 -- "$realpath"
  fi'
zstyle ':fzf-tab:complete:(z|zshz):*' fzf-preview 'lez -L 3 -gh --git --icons=auto --color=always --color-scale=all --tree $word | head -80'
zstyle ':fzf-tab:complete:brew-(info|install|upgrade):*' fzf-preview 'F=( -c %Y ); [[ $(uname) == Darwin ]] && F=( -f %m ); CACHE="/tmp/brew-info-$word"; [[ -f $CACHE && $((EPOCHSECONDS - $(stat $F $CACHE))) -lt 86400 ]] || HOMEBREW_COLOR=1 brew info $word 2>/dev/null >$CACHE; cat $CACHE'
zstyle ':fzf-tab:complete:just:*' fzf-preview \
  'just --show $word 2>/dev/null | bat --color=always --style=plain -l Makefile'

(( $+commands[atuin] )) && export ATUIN_NOBIND='true'
DISABLE_MAGIC_FUNCTIONS=true
FZF_DEFAULT_COMMAND='fd --hidden --type l --type f --type d --exclude .git --exclude .cache'
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_FOUND="bold,underline"
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_NOT_FOUND="bg=red,fg=white,bold,underline"
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZVM_CLIPBOARD_COPY_CMD='clipcopy'
ZVM_CLIPBOARD_PASTE_CMD='clippaste'
ZVM_INIT_MODE=sourcing
# The NEX engine currently leaves normal-mode y, d and c on Zsh's built-in
# widgets, bypassing zsh-vi-mode's operators and clipboard integration.
ZVM_READKEY_ENGINE=zle
ZVM_SYSTEM_CLIPBOARD_ENABLED=true
ZVM_VI_HIGHLIGHT_BACKGROUND=#636DA6
ZVM_VI_HIGHLIGHT_FOREGROUND=#82AAFF
ZVM_VI_SURROUND_BINDKEY='s-prefix'
