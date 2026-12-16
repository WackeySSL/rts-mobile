#!/usr/bin/env bash
# Offline test of scripts/ci/apt-drop-unsigned.sh on a temporary sources directory: a `.list` and
# a deb822 `.sources` file naming packages.microsoft.com are moved aside, a third source stays, and an
# empty or missing directory is no change. ci.yml runs it in the checks job. No network, no root.
# Usage: bash scripts/ci/test-apt-drop-unsigned.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
script="$repo/scripts/ci/apt-drop-unsigned.sh"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export SUDO=""
fails=0
check() { "$@" || { echo "FAIL: $what"; fails=$((fails + 1)); }; }

src="$root/sources"
mkdir -p "$src"
echo "deb [arch=amd64] https://packages.microsoft.com/ubuntu/24.04/prod noble main" >"$src/microsoft-prod.list"
printf 'Types: deb\nURIs: https://packages.microsoft.com/repos/azure-cli/\nSuites: noble\nComponents: main\n' \
  >"$src/azure-cli.sources"
printf 'Types: deb\nURIs: http://azure.archive.ubuntu.com/ubuntu/\nSuites: noble\nComponents: main\n' \
  >"$src/ubuntu.sources"
got=0
APT_SOURCES_DIR="$src" bash "$script" >"$root/out" 2>&1 || got=$?
what="the run exits 0"
check test "$got" -eq 0
what="the .list naming packages.microsoft.com is moved aside"
check test ! -e "$src/microsoft-prod.list"
check test -e "$src/microsoft-prod.list.disabled"
what="the deb822 .sources naming packages.microsoft.com is moved aside"
check test ! -e "$src/azure-cli.sources"
check test -e "$src/azure-cli.sources.disabled"
what="the Ubuntu source stays"
check test -e "$src/ubuntu.sources"
what="one line per file moved"
check test "$(grep -c "apt-drop-unsigned: moved" "$root/out")" -eq 2

got=0
APT_SOURCES_DIR="$src" bash "$script" >"$root/out" 2>&1 || got=$?
what="a second run moves nothing and exits 0"
check test "$got" -eq 0
check test ! -s "$root/out"

mkdir -p "$root/empty"
got=0
APT_SOURCES_DIR="$root/empty" bash "$script" >"$root/out" 2>&1 || got=$?
what="an empty directory exits 0 with no output"
check test "$got" -eq 0
check test ! -s "$root/out"

got=0
APT_SOURCES_DIR="$root/missing" bash "$script" >"$root/out" 2>&1 || got=$?
what="a missing directory exits 0"
check test "$got" -eq 0

[ "$fails" -eq 0 ] && echo "test-apt-drop-unsigned: all cases pass" || exit 1
