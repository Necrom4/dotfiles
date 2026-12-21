bindkey -v

_setup_vi_insert_keybindings() {
  zvm_bindkey viins '^x' clear-screen
  zvm_bindkey viins '^h' vi-backward-char
  zvm_bindkey viins '^l' vi-forward-char
}
zvm_after_init_commands+=(_setup_vi_insert_keybindings)

insert-newline() {
  LBUFFER+="${RBUFFER[1]}"$'\n'
  RBUFFER="${RBUFFER[2,-1]}"
}
zle -N insert-newline

_setup_vicmd() {
  bindkey -M vicmd "^N" insert-newline
}
zvm_after_lazy_keybindings_commands+=(_setup_vicmd)

_setup_history_substring_search_keybindings() {
  _zsh_autosuggest_start
  bindkey -M viins '^[[A' history-substring-search-up
  bindkey -M viins '^[[B' history-substring-search-down
  [[ -n "$terminfo[kcuu1]" ]] && bindkey -M viins "$terminfo[kcuu1]" history-substring-search-up
  [[ -n "$terminfo[kcud1]" ]] && bindkey -M viins "$terminfo[kcud1]" history-substring-search-down
  bindkey -M viins "^k" history-substring-search-up
  bindkey -M viins "^j" history-substring-search-down
  if (( $+commands[atuin] )); then
    bindkey -M vicmd "k" history-substring-search-up
    bindkey -M vicmd "j" history-substring-search-down
  fi
}

_setup_atuin_keybindings() {
  bindkey -M viins "^r" atuin-search
  bindkey -M vicmd "k" atuin-up-search-vicmd
  bindkey -M vicmd "^r" atuin-search-vicmd
}

_setup_jq-zsh-plugin_keybindings() {
  bindkey -M vicmd "J" jq-complete
}
