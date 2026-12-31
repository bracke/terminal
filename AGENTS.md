# Agent instructions — terminal

Linux GLFW/Vulkan terminal emulator application.

This crate pins its GNAT toolchain via Alire. Build and test with `alr`, not
system GNAT / GPRBuild / GNATprove / GNATdoc tools on `PATH` — `alr exec -- gnatls --version` must report the pinned GNAT.

```sh
alr build
```

## Ada automation

Use Ada 2022 for automation, including builds, tests, fixture generators,
benchmarks, release checks and CI helpers. Do not create, generate, restore
or run scripts. This includes temporary wrappers and inline interpreter
commands. Use the existing compiled tools and pass arguments directly.
If a tool is missing, implement it in Ada and document how to build and
test it. Keep test inputs as data and use compiled helpers for executable
fixtures.

Use `tools/bin/release_tool` for packaging, installation and updates.
See [release commands](docs/update_channels.md). Keep interactive shell
bindings minimal and send events through the compiled `terminal_event`.
