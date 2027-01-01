bindkey -v
KEYTIMEOUT=10

HISTSIZE=50000
SAVEHIST=50000
setopt inc_append_history hist_ignore_all_dups

autoload -U compinit; compinit

eval "$(fnm env --use-on-cd)"

setopt auto_cd

alias v='nvim'
alias g='git'

alias vt='v ~/.config/tmux'
alias vz='v ~/.config/zsh'
alias vv='v ~/.config/nvim'
alias va='v ~/.config/alacritty'

alias gs='g switch'
alias ga='g add'
alias gaa='g add .'
alias gstat='g status'
gss() {
  local b
  b="$(git branch --format='%(refname:short)' | fzf)" || return
  git switch "$b"
}

grm() {
  git fetch origin || return
  local onto="${1:-main}"
  case "$onto" in
    origin/*) git rebase "$onto" ;;
    *)
      if git rev-parse --verify -q "origin/$onto" >/dev/null; then
        git rebase "origin/$onto"
      else
        git rebase "$onto"
      fi
      ;;
  esac
}

alias doc='$HOME/Documents'
alias dow='$HOME/Downloads'
alias pet='$HOME/Documents/work/pets'
alias dot='$HOME/.config'
alias work='$HOME/Documents/work'

alias tmuxk='tmux kill-session -t'
alias tmuxa='tmux attach -t'
alias tmuxl='tmux list-sessions'

alias cat='bat --style=plain'
alias l='eza -alg --git --icons --group-directories-first --time-style=long-iso'
alias envs='env | sort | bat -l ini --style=plain'

alias jqpp='jq -C . | less -R'


source ${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source ${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh-autosuggestions/zsh-autosuggestions.zsh

export FZF_DEFAULT_COMMAND='fd --hidden --follow'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow'
export FZF_DEFAULT_OPTS='--layout=reverse --border --info=inline'
export FZF_TMUX_OPTS='-p 80%,70%'
export FZF_CTRL_T_OPTS='--preview "bat --style=plain --color=always {} 2>/dev/null || eza -alg {}"'
export FZF_ALT_C_OPTS='--preview "eza -alg {}"'
source ${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/key-bindings.zsh

eval "$(starship init zsh)"
eval "$(zoxide init zsh)"

[[ -f "$ZDOTDIR/agent.local.zsh" ]] && source "$ZDOTDIR/agent.local.zsh"
[[ -f "$ZDOTDIR/.zshrc.local" ]] && source "$ZDOTDIR/.zshrc.local"
[[ -f "$ZDOTDIR/aliases.local" ]] && source "$ZDOTDIR/aliases.local"
source "$ZDOTDIR/projects.zsh"

autosuggest-tab() {
  if [[ -n ${POSTDISPLAY-} ]]; then
    zle autosuggest-accept
  else
    zle complete-word
  fi
}
zle -N autosuggest-tab
typeset -ga ZSH_AUTOSUGGEST_IGNORE_WIDGETS
ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(autosuggest-tab)
bindkey -M viins '^I' autosuggest-tab
for seq in '^[[Z' '^[[27;2;9~' '^[[9;2u'; do
  bindkey -M viins "$seq" complete-word
done
