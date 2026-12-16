#!/usr/bin/env bash
# Moves aside every apt source file that names packages.microsoft.com: on 2026-12-16 the runner
# image's Microsoft source answered 403 ("no longer signed"), so every `apt-get update` exited non-zero,
# in apt-install.sh and in `playwright install-deps` alike. We use nothing from that repository (dotnet,
# pwsh, azure-cli). Each matching `.list` or deb822 `.sources` file under the sources directory is renamed
# to `<file>.disabled` (apt reads neither), with one line per file; no match is no change. apt-install.sh
# runs it first, and every workflow step that runs apt-get itself (Playwright's install-deps) runs it before.
# Usage: bash scripts/ci/apt-drop-unsigned.sh
# Env:   APT_SOURCES_DIR (/etc/apt/sources.list.d), SUDO (sudo; empty as root).
# Exit:  0 done (also when nothing matched or the directory is missing), 1 a file could not be moved.
set -euo pipefail

dir="${APT_SOURCES_DIR:-/etc/apt/sources.list.d}"
if [ "$(id -u)" = 0 ]; then sudo_cmd="${SUDO-}"; else sudo_cmd="${SUDO-sudo}"; fi
[ -d "$dir" ] || exit 0
for file in "$dir"/*.list "$dir"/*.sources; do
  [ -f "$file" ] || continue
  grep -q "packages\.microsoft\.com" "$file" || continue
  $sudo_cmd mv "$file" "$file.disabled"
  echo "apt-drop-unsigned: moved $file aside ($file.disabled): it names packages.microsoft.com"
done
