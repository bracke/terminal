# Shell integration

Build the terminal and its Ada companion `bin/terminal_event` with `alr build`.
The release tool installs the helper beside the shell bindings. Automatic
integration sets `BRACKE_TERMINAL_EVENT` to the helper's path before loading
the binding. For manual integration set that variable to the absolute path
of the installed helper before sourcing the matching file.

The shell bindings observe prompt and execution events. The Ada program
encodes the current path for OSC 7 and emits OSC 133 command boundaries.
Run `bin/terminal_event start` or `bin/terminal_event prompt "/tmp/a b" 42`
through `od -An -tx1` to inspect the bytes. A space becomes %20 and the
prompt follows the exit status without a trailing newline.
