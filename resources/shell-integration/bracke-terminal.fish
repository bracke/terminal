# Bracke Terminal shell integration for interactive Fish.
status is-interactive; or exit 0
set -q BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED; and exit 0
set -gx BRACKE_TERMINAL_SHELL_INTEGRATION_LOADED 1

function __bracke_prompt --on-event fish_prompt
    "$BRACKE_TERMINAL_EVENT" prompt "$PWD"
end

function __bracke_preexec --on-event fish_preexec
    "$BRACKE_TERMINAL_EVENT" start
end

function __bracke_postexec --on-event fish_postexec
    "$BRACKE_TERMINAL_EVENT" finish $status
end
