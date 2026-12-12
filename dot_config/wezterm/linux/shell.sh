# Graphite prompt integration for bash and zsh: the Linux counterpart of Shell.ps1.
# WezTerm tabs and new tmux panes load it through linux/bashrc or linux/zsh, after
# your own ~/.bashrc or ~/.zshrc. Sourcing it yourself as well is harmless. It sends the same signals as Shell.ps1: the current folder (OSC 7), prompt marks
# (OSC 133) and the GRAPHITE_CWD / GRAPHITE_MUX user vars that the tab titles use.
# Set GRAPHITE_PROMPT=0 before it loads to keep your own prompt; the marks stay.
# When Starship is installed it draws the prompt (config: ~/.config/starship.toml),
# as in Shell.ps1; without it the plain prompt below is used.

[ -n "${GRAPHITE_SHELL_LOADED:-}" ] && return 0
GRAPHITE_SHELL_LOADED=1

__graphite_starship=
if [ "${GRAPHITE_PROMPT:-1}" != 0 ] && command -v starship >/dev/null 2>&1; then
  __graphite_starship=1
  export STARSHIP_SHELL="${BASH_VERSION:+bash}${ZSH_VERSION:+zsh}"
fi

# eza for ls when installed: icons, folders first.
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -l --icons=auto --group-directories-first --git --no-user --time-style=relative'
  alias lt='eza --tree --level=2 --icons=auto --group-directories-first --git-ignore'
fi

# The version a project asks for, read from its files in the current folder, goes
# to Starship through GRAPHITE_*_REQUIRED and shows next to the installed version
# (the same files as Shell.ps1).
__graphite_first_line() { [ -f "$1" ] && sed -n 's/\r$//; s/^[[:space:]]*//; s/[[:space:]]*$//; /./{p;q;}' "$1"; }
__graphite_required() {
  local php= node= python=
  [ -f composer.json ] && php="$(sed -n '/"require"[[:space:]]*:/,/}/s/.*"php"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' composer.json | head -n 1)"
  [ -f package.json ] && node="$(sed -n '/"engines"[[:space:]]*:/,/}/s/.*"node"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' package.json | head -n 1)"
  [ -z "$node" ] && node="$(__graphite_first_line .nvmrc)"
  [ -z "$node" ] && node="$(__graphite_first_line .node-version)"
  [ -f pyproject.toml ] && python="$(sed -n "s/^[[:space:]]*requires-python[[:space:]]*=[[:space:]]*[\"']\([^\"']*\).*/\1/p" pyproject.toml | head -n 1)"
  [ -z "$python" ] && python="$(__graphite_first_line .python-version)"
  unset GRAPHITE_PHP_REQUIRED GRAPHITE_NODE_REQUIRED GRAPHITE_PYTHON_REQUIRED
  [ -n "$php" ] && export GRAPHITE_PHP_REQUIRED="$php"
  [ -n "$node" ] && export GRAPHITE_NODE_REQUIRED="$node"
  [ -n "$python" ] && export GRAPHITE_PYTHON_REQUIRED="$python"
  return 0
}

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
    if [ -n "$__graphite_starship" ]; then
      __graphite_required
      local args=(prompt --status="$s" --jobs="$(jobs -p | wc -l)" --terminal-width="$(( ${COLUMNS:-80} - 1 ))")
      if [ -n "${__graphite_started:-}" ]; then
        args+=(--cmd-duration="$(( (${EPOCHREALTIME/[.,]/} - __graphite_started) / 1000 ))")
        __graphite_started=
      fi
      PS1="$(starship "${args[@]}")"'\[\e]133;B\a\]'
    fi
    return "$s"
  }
  # Runs first so it sees the command's exit status; keeps any existing entries.
  PROMPT_COMMAND=(__graphite_precmd "${PROMPT_COMMAND[@]}")
  PS0="${PS0:-}"$'\033]133;C\007'
  # Records when a command starts (microseconds) for Starship's duration; prints nothing.
  [ -n "$__graphite_starship" ] && PS0="$PS0"'${__graphite_noop[__graphite_started=${EPOCHREALTIME/[.,]/}]}'
  if [ -n "$__graphite_starship" ]; then
    : # __graphite_precmd sets PS1 before every prompt
  elif [ "${GRAPHITE_PROMPT:-1}" != 0 ]; then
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
    if [ -n "$__graphite_starship" ]; then
      __graphite_required
      local args=(prompt --status="$s" --jobs="${#jobstates}" --terminal-width="$(( COLUMNS - 1 ))")
      if [ -n "${__graphite_started:-}" ]; then
        args+=(--cmd-duration="$(( int((EPOCHREALTIME - __graphite_started) * 1000) ))")
        __graphite_started=
      fi
      __graphite_starship_text="$(starship "${args[@]}")"
    fi
    return "$s"
  }
  zmodload zsh/datetime zsh/parameter 2>/dev/null
  __graphite_preexec() { printf '\033]133;C\007'; __graphite_started=$EPOCHREALTIME; }
  precmd_functions=(__graphite_precmd $precmd_functions)
  preexec_functions=($preexec_functions __graphite_preexec)
  setopt prompt_subst
  if [ -n "$__graphite_starship" ]; then
    PROMPT=$'${__graphite_starship_text}%{\e]133;B\a%}'
  elif [ "${GRAPHITE_PROMPT:-1}" != 0 ]; then
    PROMPT=$'\n  %{\e[34m%}${__graphite_path}%{\e[35m%}${__graphite_branch_text}%{\e[0m%}\n  %{\e[${__graphite_tone}m%}❯%{\e[0m%} %{\e]133;B\a%}'
  else
    PROMPT="${PROMPT}"$'%{\e]133;B\a%}'
  fi
fi
