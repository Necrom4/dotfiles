zinit light-mode for \
  zdharma-continuum/zinit-annex-as-monitor \
  zdharma-continuum/zinit-annex-bin-gem-node \
  zdharma-continuum/zinit-annex-patch-dl \
  zdharma-continuum/zinit-annex-rust

# Synchronously-loaded plugins (needed immediately)
zinit ice depth"1"
zinit light romkatv/powerlevel10k
zinit snippet OMZL::history.zsh
zinit wait"0a" lucid light-mode depth"1" for jeffreytse/zsh-vi-mode

# Interactive UX plugins (load first after prompt, ~instant)
zinit wait"0a" lucid light-mode for \
  zsh-users/zsh-autosuggestions \
    atload'_setup_history_substring_search_keybindings' \
  zsh-users/zsh-history-substring-search

# Syntax highlighting + compinit
zinit wait"0b" lucid light-mode for \
    atinit"ZINIT[COMPINIT_OPTS]=-C; zicompinit; zicdreplay" \
  zdharma-continuum/fast-syntax-highlighting

# Aliases, completions, tools
zinit wait"0c" lucid for \
  OMZL::compfix.zsh \
  OMZL::directories.zsh \
  OMZP::ansible \
  OMZP::argocd \
  OMZP::azure \
  OMZP::cp \
  OMZP::docker \
  OMZP::docker-compose \
    atload'unalias x 2>/dev/null' \
  OMZP::extract \
  OMZP::gem \
  OMZP::gh \
  OMZP::git \
  OMZP::helm \
  OMZP::k9s \
  OMZP::kubectl \
  OMZP::minikube \
  OMZP::mise \
  OMZP::npm \
  OMZP::pip \
  OMZP::python \
  OMZP::rake \
  OMZP::rsync \
  OMZP::ruby \
  OMZP::tailscale \
  OMZP::taskwarrior \
    atclone'curl -sLo tmux.extra.conf https://github.com/ohmyzsh/ohmyzsh/raw/master/plugins/tmux/tmux.extra.conf' \
    atpull'%atclone' \
  OMZP::tmux \
    atload'unalias ya 2>/dev/null' \
  OMZP::yarn \
  OMZP::z \
    as"completion" \
  OMZ::plugins/z/_z \
    atload'_setup_atuin_keybindings' \
    if'(( $+commands[atuin] ))' \
  atuinsh/atuin \
  Aloxaf/fzf-tab \
  rswrz/timewarrior-omz \
    blockf \
  zsh-users/zsh-completions

# Use the client clipboard for vi-mode yanks in direct SSH and Mosh shells.
if [[ -z ${TMUX:-} && -n ${SSH_CONNECTION:-}${SSH_CLIENT:-} ]]; then
  export ZSH_CLIPBOARD_OSC52="${ZSH_CLIPBOARD_OSC52:-always}"
fi

# Deferred plugins
zinit wait"1" lucid for \
  OMZL::clipboard.zsh \
  OMZL::completion.zsh \
  OMZL::functions.zsh \
  OMZL::grep.zsh \
  OMZL::misc.zsh \
  OMZL::spectrum.zsh \
  OMZL::termsupport.zsh \
  OMZP::alias-finder \
    atclone'
      curl -sLo cheatsheet.py https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/plugins/aliases/cheatsheet.py;
      curl -sLo termcolor.py https://raw.githubusercontent.com/termcolor/termcolor/1.1.0/termcolor.py' \
    atpull'%atclone' \
  OMZP::aliases \
  OMZP::colored-man-pages \
  OMZP::grc \
  OMZP::jsontools \
  OMZP::rails \
  OMZP::web-search \
    atload'_setup_jq-zsh-plugin_keybindings' \
  reegnz/jq-zsh-plugin

# Override plugin aliases
zinit wait"1b" lucid for \
    atload"override_aliases" \
  zdharma-continuum/null
