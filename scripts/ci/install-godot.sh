#!/usr/bin/env bash
# Installs the official Godot editor of the host (Linux x86_64; Linux arm64, P51b; the universal macOS app on a Mac,
# row 287) and the web (no-threads) export templates, which are the same on all; --android adds more.
# Usage: bash scripts/ci/install-godot.sh [--android] [--android-release] [--android-source]
#   --android          also fetch templates/android_debug.apk (127 MB, ADR 0005 section 2)
#   --android-release  also fetch templates/android_release.apk (105 MB), the template of the perf APK (P51r)
#   --android-source   also fetch templates/android_source.zip (214 MB), the Gradle build template that
#                      export-android.sh --aab installs into android/build/ (P410b, ADR 0040 section 2)
# Shared by .github/workflows/ci.yml and preview.yml. Idempotent: on an actions/cache hit it only
# re-verifies the templates and re-links the editor. The 1.28 GB template archive is never
# downloaded in full: the members are read with HTTP Range requests
# (scripts/ci/remote_zip.py) and checked against pinned SHA-256s.
# Changing the Godot version is a stack change: new ADR, then update the pins below.
# Env (all optional): GODOT_VERSION (must be 4.7.2), GODOT_HOME, GODOT_BIN_DIR, TEMPLATES_DIR.
# Exit: 0 ok; 1 download, hash or version mismatch; 2 unsupported GODOT_VERSION or usage error.
set -euo pipefail

WITH_ANDROID=0
WITH_ANDROID_RELEASE=0
WITH_ANDROID_SOURCE=0
for arg in "$@"; do
  case "$arg" in
    --android) WITH_ANDROID=1 ;;
    --android-release) WITH_ANDROID_RELEASE=1 ;;
    --android-source) WITH_ANDROID_SOURCE=1 ;;
    *)
      echo "usage: bash scripts/ci/install-godot.sh [--android] [--android-release] [--android-source]" >&2
      exit 2
      ;;
  esac
done

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
PINNED_VERSION="4.7.2"
# SHA-512 of Godot_v4.7.2-stable_linux.x86_64.zip and of Godot_v4.7.2-stable_linux.arm64.zip (P51b, the
# determinism job on ubuntu-24.04-arm): the lines in the official godot-builds 4.7.2-stable SHA512-SUMS.txt.
# The live file is compared with them below as well. The macOS line is of Godot_v4.7.2-stable_macos.universal.zip, from
# the same list, and equals the file downloaded on 2026-12-25.
EDITOR_SHA512_X86_64="9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65"
EDITOR_SHA512_ARM64="dd59918da086bd49bde2f5450b5e567ff8650cbde9abbd7b8f4ca1197ff8c609baa38834666d032deafb47099078d7822279e2a0e06e5665745468f26533e7e2"
EDITOR_SHA512_MACOS="38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca"
# SHA-256 of the members as stored in Godot_v4.7.2-stable_export_templates.tpz.
TEMPLATE_SUMS="38885c88f75abbc797a1db7559719800279a00cfb9fa8b2e2868a7f6f84bad2e  version.txt
d3ee2f08cef0cf3cf6678a6355a92a8db48ccdd35cbd2e8bfd5f0e8a0b4032a0  web_nothreads_release.zip
08962aefef811b603541d7951ac67ef00413aad2d978855183c28adee98f626a  web_nothreads_debug.zip"
# Same for templates/android_debug.apk (127 260 725 bytes), computed on 2026-10-11 from the .tpz.
ANDROID_SUM="59e0073f0fa59f552684a861d8f4266b0b34b488a140d6657eac7dd70d1a0a0d  android_debug.apk"
# Same for templates/android_release.apk (104 803 333 bytes), computed on 2026-10-12 from the same .tpz by
# scripts/ci/remote_zip.py (zip CRC checked) and read again on 2026-10-21 (P51r).
ANDROID_RELEASE_SUM="6d1bb2cfa126a1b1c87e064a35b3cbd181bef0ec784dec1efd1d64dffa8be6cb  android_release.apk"
# Same for templates/android_source.zip (214 418 211 bytes), computed on 2026-11-15 (P410b)
# from the same .tpz by scripts/ci/remote_zip.py (zip CRC checked). export-android.sh --aab reads this line.
ANDROID_SOURCE_SUM="a15416b528efb0a19a7d187e4d9f4e5336d0689144b111329fb4bd12c4447ad3  android_source.zip"
MEMBERS="templates/version.txt templates/web_nothreads_release.zip templates/web_nothreads_debug.zip"
if [ "$WITH_ANDROID" = 1 ]; then
  TEMPLATE_SUMS="$TEMPLATE_SUMS
$ANDROID_SUM"
  MEMBERS="$MEMBERS templates/android_debug.apk"
fi
if [ "$WITH_ANDROID_RELEASE" = 1 ]; then
  TEMPLATE_SUMS="$TEMPLATE_SUMS
$ANDROID_RELEASE_SUM"
  MEMBERS="$MEMBERS templates/android_release.apk"
fi

if [ "$WITH_ANDROID_SOURCE" = 1 ]; then
  TEMPLATE_SUMS="$TEMPLATE_SUMS
$ANDROID_SOURCE_SUM"
  MEMBERS="$MEMBERS templates/android_source.zip"
fi

if [ "$GODOT_VERSION" != "$PINNED_VERSION" ]; then
  echo "install-godot.sh pins Godot $PINNED_VERSION; update the hashes for $GODOT_VERSION first." >&2
  exit 2
fi

BASE="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/ci/host-tools.sh
. "$HERE/host-tools.sh"
# The editor of the host: the universal app on a Mac, the Linux arm64 build on an arm64 Linux machine, else Linux x86_64.
# EDITOR_MEMBER is what is unpacked from the zip, BIN_NAME the binary in it.
EDITOR_BUILD="linux.x86_64"
EDITOR_SHA512="$EDITOR_SHA512_X86_64"
if [ "$HOST_OS" = "Darwin" ]; then
  EDITOR_BUILD="macos.universal"
  EDITOR_SHA512="$EDITOR_SHA512_MACOS"
else
  case "$(uname -m)" in aarch64 | arm64) EDITOR_BUILD="linux.arm64"; EDITOR_SHA512="$EDITOR_SHA512_ARM64" ;; esac
fi
ZIP="Godot_v${GODOT_VERSION}-stable_${EDITOR_BUILD}.zip"
EDITOR_MEMBER="Godot_v${GODOT_VERSION}-stable_${EDITOR_BUILD}"
BIN_NAME="$EDITOR_MEMBER"
if [ "$HOST_OS" = "Darwin" ]; then
  EDITOR_MEMBER="Godot.app"
  BIN_NAME="Godot.app/Contents/MacOS/Godot"
fi
GODOT_HOME="${GODOT_HOME:-$HOME/.local/opt/godot-${GODOT_VERSION}}"
GODOT_BIN_DIR="${GODOT_BIN_DIR:-$HOME/.local/bin}"
TEMPLATES_DIR="${TEMPLATES_DIR:-$(godot_data_dir)/export_templates/${GODOT_VERSION}.stable}"

# A Mac takes shasum also where it has a sha256sum of its own (macOS 15): the checksum list below needs -c --quiet.
sha512() { if [ "$HOST_OS" != Darwin ] && command -v sha512sum >/dev/null; then sha512sum "$@"; else shasum -a 512 "$@"; fi; }
sha256() { if [ "$HOST_OS" != Darwin ] && command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

tmp=""
trap '[ -z "$tmp" ] || rm -rf "$tmp"' EXIT

# 1. Editor binary
if [ ! -x "$GODOT_HOME/$BIN_NAME" ]; then
  tmp="$(mktemp -d)"
  curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors -o "$tmp/$ZIP" "$BASE/$ZIP"
  curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors -o "$tmp/SHA512-SUMS.txt" "$BASE/SHA512-SUMS.txt"
  official="$(awk -v f="$ZIP" '$2 == f { print $1 }' "$tmp/SHA512-SUMS.txt")"
  actual="$(sha512 "$tmp/$ZIP" | awk '{ print $1 }')"
  if [ "$official" != "$EDITOR_SHA512" ] || [ "$actual" != "$EDITOR_SHA512" ]; then
    echo "SHA-512 mismatch for $ZIP" >&2
    echo "  pinned:   $EDITOR_SHA512" >&2
    echo "  official: $official" >&2
    echo "  actual:   $actual" >&2
    exit 1
  fi
  mkdir -p "$GODOT_HOME"
  # The whole app on a Mac, one file on Linux; unpacked beside its place first, so that a stopped run leaves no half app.
  unzip -q "$tmp/$ZIP" "$EDITOR_MEMBER" "$EDITOR_MEMBER/*" -d "$tmp/editor" || [ "$?" -eq 11 ]
  rm -rf "${GODOT_HOME:?}/$EDITOR_MEMBER"
  mv "$tmp/editor/$EDITOR_MEMBER" "$GODOT_HOME/$EDITOR_MEMBER"
  chmod +x "$GODOT_HOME/$BIN_NAME"
  rm -rf "$tmp"
  tmp=""
fi
mkdir -p "$GODOT_BIN_DIR"
ln -sf "$GODOT_HOME/$BIN_NAME" "$GODOT_BIN_DIR/godot"
# Later steps of the same job find `godot` (and pipx tools in the same dir) on PATH.
if [ -n "${GITHUB_PATH:-}" ]; then echo "$GODOT_BIN_DIR" >> "$GITHUB_PATH"; fi

# 2. Export templates (web no-threads; with --android also android_debug.apk, with --android-release android_release.apk,
# with --android-source android_source.zip),
# fetched by range from the .tpz
templates_ok() {
  [ -d "$TEMPLATES_DIR" ] || return 1
  (cd "$TEMPLATES_DIR" && echo "$TEMPLATE_SUMS" | sha256 -c --quiet - >/dev/null 2>&1)
}
if ! templates_ok; then
  mkdir -p "$TEMPLATES_DIR"
  # shellcheck disable=SC2086 # MEMBERS is a list of words on purpose
  python3 -I "$HERE/remote_zip.py" extract "$BASE/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
    "$TEMPLATES_DIR" $MEMBERS
  (cd "$TEMPLATES_DIR" && echo "$TEMPLATE_SUMS" | sha256 -c -)
fi
if [ "$(cat "$TEMPLATES_DIR/version.txt")" != "${GODOT_VERSION}.stable" ]; then
  echo "unexpected template version.txt" >&2
  exit 1
fi

# 3. The editor runs and is the pinned version.
reported="$("$GODOT_BIN_DIR/godot" --headless --version)"
reported="$(printf '%s\n' "${reported%%$'\n'*}" | cut -d. -f1-4)"
if [ "$reported" != "${GODOT_VERSION}.stable" ]; then
  echo "unexpected editor version: $reported" >&2
  exit 1
fi
echo "Godot $GODOT_VERSION ready: $GODOT_BIN_DIR/godot, templates in $TEMPLATES_DIR"
