# Graphite prompt integration for bash and zsh: the Linux counterpart of Shell.ps1.
# WezTerm tabs and new tmux panes load it through linux/bashrc or linux/zsh, after
# your own ~/.bashrc or ~/.zshrc. Sourcing it yourself as well is harmless. It sends the same signals as Shell.ps1: the current folder (OSC 7), prompt marks
# (OSC 133) and the GRAPHITE_CWD / GRAPHITE_MUX user vars that the tab titles use.
# Set GRAPHITE_PROMPT=0 before it loads to keep your own prompt; the marks stay.

[ -n "${GRAPHITE_SHELL_LOADED:-}" ] && return 0
GRAPHITE_SHELL_LOADED=1

__graphite_b64() { printf '%s' "$1" | base64 | tr -d '\n'; }

# Reads .git/HEAD directly instead of running git, like Shell.ps1.
__graphite_branch() {
  local dir="$PWD" gitdir line head
  while :; do
    if [ -e "$dir/.git" ]; then
      gitdir="$dir/.git"
      if [ -f "$gitdir" ]; then
        IFS= read -r line < "$gitdir" || return
        gitdir="${line#gitdir: }"
        case "$gitdir" in /*) ;; *) gitdir="$dir/$gitdir" ;; esac
      fi
      IFS= read -r head < "$gitdir/HEAD" || return
      case "$head" in
        "ref: refs/heads/"*) printf '%s' "${head#ref: refs/heads/}" ;;
        *) [ "${#head}" -ge 7 ] && printf '@%s' "${head:0:7}" ;;
      esac
      return
    fi
    [ "$dir" = / ] && return
    dir="${dir%/*}"; [ -z "$dir" ] && dir=/
  done
}

# OSC 7 and user vars, then the prompt-start mark. $1 is the last exit status.
__graphite_report() {
  printf '\033]133;D;%s\007' "$1"
  printf '\033]7;file://%s%s\033\\' "${HOSTNAME:-${HOST:-}}" "${PWD// /%20}"
  printf '\033]1337;SetUserVar=GRAPHITE_CWD=%s\007' "$(__graphite_b64 "${PWD##*/}")"
  if [ -n "${TMUX:-}" ]; then printf '\033]1337;SetUserVar=GRAPHITE_MUX=MQ==\007'
  else printf '\033]1337;SetUserVar=GRAPHITE_MUX=MA==\007'; fi
  printf '\033]133;A\007'
}

# Fills the variables the prompt shows. $1 is the last exit status.
__graphite_fill() {
  case "$PWD" in
    "$HOME") __graphite_path='~' ;;
    "$HOME"/*) __graphite_path="~${PWD#"$HOME"}" ;;
    *) __graphite_path="$PWD" ;;
  esac
  [ -n "${TMUX:-}" ] && __graphite_path="${PWD##*/}"
  local branch icon=$'' # Nerd Font git-branch glyph, as in Shell.ps1
  branch="$(__graphite_branch)"
  __graphite_branch_text="${branch:+  $icon $branch}"
  if [ "$1" = 0 ]; then __graphite_tone=32; else __graphite_tone=31; fi
}

if [ -n "${BASH_VERSION:-}" ]; then
  __graphite_precmd() {
    local s=$?
    __graphite_report "$s"
    __graphite_fill "$s"
    return "$s"
  }
  # Runs first so it sees the command's exit status; keeps any existing entries.
  PROMPT_COMMAND=(__graphite_precmd "${PROMPT_COMMAND[@]}")
  PS0="${PS0:-}"$'\033]133;C\007'
  if [ "${GRAPHITE_PROMPT:-1}" != 0 ]; then
    # Colors are the 16 ANSI colors, so the prompt follows the WezTerm theme.
    PS1='\n  \[\e[34m\]${__graphite_path}\[\e[35m\]${__graphite_branch_text}\[\e[0m\]\n  \[\e[${__graphite_tone}m\]❯\[\e[0m\] \[\e]133;B\a\]'
  else
    PS1="${PS1}"'\[\e]133;B\a\]'
  fi
elif [ -n "${ZSH_VERSION:-}" ]; then
  __graphite_precmd() {
    local s=$?
    __graphite_report "$s"
    __graphite_fill "$s"
    # % starts a prompt escape in zsh, so double any in folder and branch names.
    __graphite_path="${__graphite_path//\%/%%}"
    __graphite_branch_text="${__graphite_branch_text//\%/%%}"
    return "$s"
  }
  __graphite_preexec() { printf '\033]133;C\007'; }
  precmd_functions=(__graphite_precmd $precmd_functions)
  preexec_functions=($preexec_functions __graphite_preexec)
  setopt prompt_subst
  if [ "${GRAPHITE_PROMPT:-1}" != 0 ]; then
    PROMPT=$'\n  %{\e[34m%}${__graphite_path}%{\e[35m%}${__graphite_branch_text}%{\e[0m%}\n  %{\e[${__graphite_tone}m%}❯%{\e[0m%} %{\e]133;B\a%}'
  else
    PROMPT="${PROMPT}"$'%{\e]133;B\a%}'
  fi
fi
