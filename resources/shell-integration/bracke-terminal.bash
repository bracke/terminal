# Bracke Terminal shell integration for interactive Bash.
[[ $- == *i* ]] || return 0
[[ -n ${BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED-} ]] && return 0
BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED=1

__bracke_prompt_command() {
    local command_status=$?
    if [[ ${__bracke_command_started-0} == 1 ]]; then
        "$BRACKE_TERMINAL_EVENT" prompt "$PWD" "$command_status"
        __bracke_command_started=0
    else
        "$BRACKE_TERMINAL_EVENT" prompt "$PWD"
    fi
    __bracke_at_prompt=1
}

__bracke_preexec() {
    [[ ${__bracke_at_prompt-0} == 1 ]] || return 0
    case ${BASH_COMMAND-} in
        __bracke_*|"${PROMPT_COMMAND-}") return 0 ;;
    esac
    __bracke_at_prompt=0
    __bracke_command_started=1
    "$BRACKE_TERMINAL_EVENT" start
}

if [[ -n ${PROMPT_COMMAND-} ]]; then
    PROMPT_COMMAND="__bracke_prompt_command;${PROMPT_COMMAND}"
else
    PROMPT_COMMAND=__bracke_prompt_command
fi
trap '__bracke_preexec' DEBUG
