eval "$(starship init zsh)"
# prompt
# %-escapes only: no forks, no cost per prompt. gruvbox dark.
# PROMPT=$'%F{#d79921}%~%f\n%# '

# OS file first: it sets fpath and ZSH_SHARE_DIR, both needed by compinit/plugins below.
case "$OSTYPE" in
  darwin*) source "${ZDOTDIR:-$HOME}/.zshrc-darwin" ;;
  linux*)  source "${ZDOTDIR:-$HOME}/.zshrc-linux"  ;;
  *)       print -u2 "unknown OSTYPE: $OSTYPE" ;;
esac

# ENV
export LANG="en_US.UTF-8"
export VISUAL=nvim
export EDITOR=nvim
export KUBE_EDITOR=nvim
export REGISTRY_AUTH_FILE=$HOME/.config/containers/auth.json

typeset -U PATH path  # dedupe: tmux re-sources this with an inherited PATH
[[ -d $HOME/.local/scripts ]] && export PATH="$HOME/.local/scripts:$PATH"
[[ -d $HOME/.opencode/bin ]] && export PATH="$HOME/.opencode/bin:$PATH"

# ZSH
# FZF: fd backends only when fd exists (legacy machines may lack it too),
# otherwise fzf falls back to its built-in find-based commands.
if command -v fd >/dev/null; then
  export FZF_DEFAULT_COMMAND="fd --hidden --strip-cwd-prefix --exclude .git --exclude .cache --exclude .venv --exclude node_modules --exclude dist --exclude target"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND="fd --type=d --hidden --strip-cwd-prefix --exclude .git --exclude .cache --exclude .venv"
fi

# gruvbox palette, keeps shell fzf in sync with tmux/nvim
export FZF_GRUVBOX="--color=bg+:#3c3836,bg:#282828,spinner:#a89984,hl:#fabd2f,fg:#ebdbb2,header:#8ec07c,info:#928374,pointer:#fabd2f,marker:#fabd2f,fg+:#ebdbb2,prompt:#928374,hl+:#fabd2f"

# In tmux fzf runs inside the FZF_TMUX popup (-p90%,70%); the popup sizes itself,
# so no --height here. Outside tmux use a plain bottom line at 50%.
if [[ -n $TMUX ]]; then
  export FZF_DEFAULT_OPTS="--border --info=inline $FZF_GRUVBOX"
else
  export FZF_DEFAULT_OPTS="--height 50% --border --info=inline $FZF_GRUVBOX"
fi
export FZF_TMUX_OPTS=" -p90%,70% "
# preview without bat (may be missing): head for files, ls for directories
export FZF_CTRL_T_OPTS="--preview 'if [ -d {} ]; then ls -la --color=always {}; else head -300 {}; fi'"
export FZF_ALT_C_OPTS="--preview 'ls -la --color=always {}'"

# completion: generate once into fpath, per each tool's own docs
# Regenerated only when the binary is newer. $commands is zsh's hash table, no fork.
() {
  local dir=$HOME/.local/share/zsh/completions tool
  [[ -d $dir ]] || mkdir -p "$dir"
  for tool in kubectl helm podman; do
    (( $+commands[$tool] )) || continue
    [[ -f $dir/_$tool && $dir/_$tool -nt $commands[$tool] ]] && continue
    case $tool in
      kubectl) command kubectl completion zsh     >"$dir/_$tool" ;;
      helm)    command helm    completion zsh     >"$dir/_$tool" ;;
      podman)  command podman  completion zsh -f "$dir/_$tool" ;;
    esac
  done
} 2>/dev/null

fpath=("$HOME/.local/share/zsh/completions" $fpath)  # must before compinit
typeset -U fpath  # .zshrc-linux prepends /usr/share/zsh/site-functions, already in default fpath

bindkey -e
# `fzf --zsh` (new integration) does not bind Tab; this line is a guard for
# legacy ~/.fzf.zsh (old fzf completion used to take ^I) on old systems.
bindkey '^I' expand-or-complete

# No -C: compinit rebuilds the dump when completion files change, and self-heals
# after a tool upgrade. Costs ~9ms vs -C. Force a rebuild with: rm ~/.zcompdump
# Ask why a dump was not loaded: compinit -w
autoload -Uz compinit && compinit

[[ -d ~/.zsh/cache ]] || mkdir -p ~/.zsh/cache
zstyle ':completion:*' use-cache on      # cache match lists per command
zstyle ':completion:*' cache-path ~/.zsh/cache

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors ''
zstyle ':completion:*' format '%B%d%b'

autoload -U select-word-style
select-word-style bash

autoload -U edit-command-line
zle -N edit-command-line
bindkey '^X^E' edit-command-line

# History
HISTFILE=$HOME/.zsh_history
HISTSIZE=100000
SAVEHIST=100000
HISTDUP=erase
REPORTTIME=5  # print `time` for commands slower than this (seconds)

setopt SHARE_HISTORY
# no APPEND_HISTORY: implied by SHARE_HISTORY
setopt HIST_IGNORE_SPACE
setopt HIST_IGNORE_ALL_DUPS  # all dups, not just back-to-back ones
setopt HIST_EXPIRE_DUPS_FIRST
setopt EXTENDED_HISTORY  # record ": <time>:<elapsed>:<command>"
setopt HIST_FIND_NO_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS
setopt GLOB_STAR_SHORT
setopt NUMERIC_GLOB_SORT
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS  # bare dir name cds into it; cd -<Tab> walks dir history
setopt INTERACTIVE_COMMENTS
setopt NO_FLOW_CONTROL
setopt NO_BEEP

# ZSH Plugins
source $ZSH_SHARE_DIR/zsh-autosuggestions/zsh-autosuggestions.zsh
typeset -g ZSH_AUTOSUGGEST_USE_ASYNC=1

source $ZSH_SHARE_DIR/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh  # must be last
ZSH_HIGHLIGHT_STYLES[comment]='fg=102'

# Colored man pages (gruvbox-ish)
export LESS=-R
export LESS_TERMCAP_md=$'\e[1;33m'   # bold
export LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[30;43m'  # standout: search hits
export LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_us=$'\e[4;36m'   # underline
export LESS_TERMCAP_ue=$'\e[0m'

# --- kubernetes ------------------------------------------------------------
# KUBECONFIG is joined on kubectl/helm call, not at shell start: glob, no
# forks, and new context files are picked up without a restart. No dir ->
# leave unset so the tool falls back to ~/.kube/config.
kubectl() {
  local dir=$HOME/.kube/configs
  if [[ -d $dir ]]; then
    local -a cfgs
    cfgs=($dir/*(N.))
    (( $#cfgs )) && export KUBECONFIG=${(j.:.)cfgs}
  fi
  command kubectl "$@"
}
# helm talks to the same clusters and reads the same KUBECONFIG
helm() {
  local dir=$HOME/.kube/configs
  if [[ -d $dir ]]; then
    local -a cfgs
    cfgs=($dir/*(N.))
    (( $#cfgs )) && export KUBECONFIG=${(j.:.)cfgs}
  fi
  command helm "$@"
}

# Aliases
alias ls='ls --color=auto'
alias l='ls -lhF'
alias ll='ls -alhF'
alias la='ls -lhtr'

# alias v='nvim'
# alias vim='nvim'

alias t='tmux new -A -s main'  # attach or create "main"
alias tl='tmux ls'
alias k=kubectl  # the KUBECONFIG wrapper above
alias docker='podman'
alias sshpw='ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no'
alias lg='lazygit'

# nvm: newest installed node goes straight to PATH; nvm.sh loads on first nvm call
export NVM_DIR="$HOME/.nvm"
if [[ -s $NVM_DIR/nvm.sh ]]; then
  () {
    local -a versions
    versions=("$NVM_DIR"/versions/node/*(Nn))  # numeric sort
    (( $#versions )) && export PATH="${versions[-1]}/bin:$PATH"
  }
  nvm() {
    unfunction nvm  # load the real nvm, then re-dispatch
    source "$NVM_DIR/nvm.sh"
    nvm "$@"
  }
fi

# legacy fzf integration is sourced per-OS:
#   macOS: .zshrc-darwin (`fzf --zsh`), Linux/Ubuntu 22.04: .zshrc-linux (~/.fzf.zsh)
