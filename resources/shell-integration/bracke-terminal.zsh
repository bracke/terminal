# Bracke Terminal shell integration for interactive Zsh.
[[ -o interactive ]] || return 0
[[ -n ${BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED-} ]] && return 0
typeset -g BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED=1
autoload -Uz add-zsh-hook

__bracke_precmd() {
    local command_status=$?
    if (( ${__bracke_command_started:-0} )); then
        "$BRACKE_TERMINAL_EVENT" prompt "$PWD" "$command_status"
        typeset -g __bracke_command_started=0
    else
        "$BRACKE_TERMINAL_EVENT" prompt "$PWD"
    fi
}

__bracke_preexec() {
    "$BRACKE_TERMINAL_EVENT" start
    typeset -g __bracke_command_started=1
}

add-zsh-hook precmd __bracke_precmd
add-zsh-hook preexec __bracke_preexec
