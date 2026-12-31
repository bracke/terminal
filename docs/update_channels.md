# Signed updates and package feeds

Release archives are reproducible, and update metadata is deliberately separate
from installation. `tools/bin/release_tool sign ARCHIVE CHANNEL BASE_URL` writes a
`bracke-update-v1` manifest for `stable`, `beta`, or `nightly`, records
the exact SHA-256 and byte length, and gives both the archive and manifest
detached minisign signatures. The signing key is read only from
`BRACKE_UPDATE_SECRET_KEY`.

Consumers verify both signatures and the manifest's digest/length with
`tools/bin/release_tool verify MANIFEST ARCHIVE PUBLIC_KEY`. No unsigned fallback is
accepted.

`tools/bin/release_tool feeds VERSION URL SHA256 SIZE DIR` substitutes a release's immutable URL,
version, SHA-256, and size into Homebrew and WinGet manifests. Debian's deb822
source requires an archive keyring through `Signed-By`. MSIX and macOS bundle
metadata live under `packaging/`; platform stores perform their own package
signature verification in addition to the detached update-channel signature.

## Build, stage and package

From the checkout root, build the application and its Ada release utility.

```sh
alr build
alr exec -- gprbuild -P tools/graphics_tools.gpr release_tool.adb
tools/bin/release_tool package obj/bracke-terminal.tar.gz
```

The package command uses GNU tar, install and tic. Without a filename it
writes `bracke-terminal-$VERSION-linux.tar.gz` in the checkout root.
The default version is `0.1.0-dev`.

Use `tools/bin/release_tool install` for a full installation. To stage the
files locally, set `DESTDIR` to an absolute staging directory and `PREFIX`
to the installation prefix (default `/usr/local`). Set
`BRACKE_TERMINAL_BINARY` to select a different executable.

For user resources alone, run `tools/bin/release_tool install-resources`.
It honors `XDG_DATA_HOME` and `TERMINFO`. Use the separate signing and
verification commands above for signed updates.
