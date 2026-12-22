# Shoji shell integration for zsh, sourced by the .zshenv Shoji puts in ZDOTDIR for its threads.
# Your own dotfiles load exactly as usual; this hooks in on the first prompt, after your .zshrc.
#
# - Reports the folder and each command to Shoji (iTerm2-style OSC 1337 sequences, never output scraping).
# - Gives `claude` and `codex` Shoji's status hooks for this shell only (--settings, -c; ~/.claude and ~/.codex are untouched).
# - After a relaunch, resumes the thread's agent session, or leaves its last command at the prompt; an Ask box chat starts Claude.

typeset -gi _shoji_running=0 _shoji_tty=1

_shoji_report() {
  builtin print -rn -- $'\e]1337;ShojiEvent='"${1//[[:cntrl:]]/ }"$'\a'
}

_shoji_precmd() {
  local code=$?
  if (( _shoji_running )); then
    _shoji_running=0
    _shoji_report "done;$code"
  fi
  _shoji_report "cwd;$PWD"
}

# A `cd x; claude` line has no prompt in between, so the folder is also reported as it changes: to the terminal kept at
# the first prompt, since a `cd` inside `{ … } > log` has its output redirected; not from subshells (`$(cd x && pwd)`).
_shoji_chpwd() {
  (( ZSH_SUBSHELL )) || _shoji_report "cwd;$PWD" >&$_shoji_tty
}

_shoji_preexec() {
  # The Ask box shows the question itself, so its command line goes.
  if [[ -n ${SHOJI_ASK-} ]]; then
    unset SHOJI_ASK
    builtin print -rn -- $'\e[H\e[2J'
  fi
  _shoji_running=1
  _shoji_report "cmd;$1"
}

_shoji_autorun() {
  add-zle-hook-widget -d line-init _shoji_autorun
  BUFFER=$SHOJI_RESUME
  unset SHOJI_RESUME
  zle accept-line
}

_shoji_init() {
  exec {_shoji_tty}>&1
  precmd_functions=(_shoji_precmd ${precmd_functions:#_shoji_init})
  preexec_functions=(_shoji_preexec $preexec_functions)
  chpwd_functions+=(_shoji_chpwd)
  if [[ -n ${SHOJI_CLAUDE_SETTINGS-} ]]; then
    claude() { SHOJI_AGENT=claude command claude --settings "$SHOJI_CLAUDE_SETTINGS" "$@" }
  fi
  if [[ -n ${SHOJI_CODEX_HOOKS-} ]]; then
    codex() { SHOJI_AGENT=codex command codex -c "$SHOJI_CODEX_HOOKS" "$@" }
  fi
  _shoji_precmd
  if [[ -n ${SHOJI_RESUME-} ]]; then
    # Accepted like a typed line, so it lands in history and runs through preexec.
    autoload -Uz add-zle-hook-widget
    zle -N _shoji_autorun
    add-zle-hook-widget line-init _shoji_autorun
  elif [[ -n ${SHOJI_PREFILL-} ]]; then
    builtin print -z -- "$SHOJI_PREFILL"
  fi
  unset SHOJI_PREFILL
}

precmd_functions+=(_shoji_init)
