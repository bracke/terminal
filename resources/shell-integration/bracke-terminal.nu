# Bracke Terminal shell event bindings for Nushell.
$env.config = ($env.config | upsert hooks.pre_prompt {
    run-external $env.BRACKE_TERMINAL_EVENT prompt $env.PWD
})
$env.config = ($env.config | upsert hooks.pre_execution {
    run-external $env.BRACKE_TERMINAL_EVENT start
})
