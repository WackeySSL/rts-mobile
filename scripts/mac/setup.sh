#!/usr/bin/env bash
# Gets a Mac ready to build the Android app (row 287, MAC1): checks every piece, says in plain words what is missing and
# what to do about it, and installs what needs neither an administrator password nor a yes to somebody's licence.
#   Installed here (into ~/.local/opt/rts-mobile and Godot's own template folder): the pinned Godot editor and its
#     Android templates (scripts/ci/install-godot.sh, checked against its pins), and SCons, gdtoolkit and clang-format in
#     a Python environment of their own, and a throwaway key for debug APKs (never a release key).
#   Only named here, for a person to install: the Xcode command line tools, JDK 17 and the Android SDK with the NDK.
#     Installing an SDK package accepts Google's licence, and that is a person's act (docs of scripts/cloud/install-android.sh).
# Nothing outside those two folders is touched: no shell profile, no other Godot, no editor settings.
# Usage: bash scripts/mac/setup.sh [--check | --env]
#   --check  changes nothing: only says what is there and what is missing
#   --env    prints the export lines that the build scripts need, alone on stdout, once everything is there:
#            eval "$(bash scripts/mac/setup.sh --env)"   No release key is ever in it.
# Env:   ANDROID_HOME (default ~/Library/Android/sdk, Android Studio's place), JAVA_HOME (used when it is a JDK 17).
# Exit:  0 everything is there, 1 something is missing (each piece is named), 2 usage error or not a Mac,
#        4 a download or an installation failed. Bash 3.2 compatible.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=scripts/ci/host-tools.sh
. "$ROOT/scripts/ci/host-tools.sh"

die() {
  local code="$1"
  shift
  echo "mac-setup: $*" >&2
  exit "$code"
}

mode=install
case "${1:-}" in
  "") ;;
  --check) mode=check ;;
  --env) mode=env ;;
  *) die 2 "unknown argument '$1' (usage: bash scripts/mac/setup.sh [--check | --env])" ;;
esac
[ $# -le 1 ] || die 2 "too many arguments (usage: bash scripts/mac/setup.sh [--check | --env])"
[ "$HOST_OS" = Darwin ] || die 2 "this script is for a Mac (a Linux cloud session uses scripts/cloud/install-android.sh)"

pin() { # NAME FILE: the value of the one line NAME="value" of a script, so that each pin stays in one place
  local value
  value="$(sed -n "s/^$1=\"\\([0-9][0-9.]*\\)\"\$/\\1/p" "$ROOT/$2")"
  [ -n "$value" ] || die 2 "$2 has no line $1=\"...\""
  echo "$value"
}
SCONS_VERSION="$(pin SCONS_VERSION scripts/build-native.sh)"
NDK_VERSION="$(pin NDK_VERSION scripts/build-native.sh)"
CLANG_FORMAT_VERSION="$(pin CLANG_FORMAT_VERSION scripts/ci/check-cpp-format.sh)"
GODOT_VERSION="$(pin PINNED_VERSION scripts/ci/install-godot.sh)"
GDTOOLKIT_VERSION="4.5.0" # as in .github/workflows/ci.yml and scripts/verify.sh
# What the Gradle template of the pinned Godot asks for (platform/android/java/app/config.gradle of its tag).
BUILD_TOOLS_VERSION="36.1.0"
PLATFORM="android-36"

home="$HOME/.local/opt/rts-mobile"
bin="$home/bin" # the only folder that goes on PATH: links to exactly the tools below
venv="$home/python"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
sdk="${sdk%/}"
ndk="$sdk/ndk/$NDK_VERSION"
debug_key="$home/debug.keystore"
templates="$(godot_data_dir)/export_templates/${GODOT_VERSION}.stable"

# Everything a person reads goes to stderr with --env, whose stdout is for the shell.
say() { if [ "$mode" = env ]; then echo "$*" >&2; else echo "$*"; fi; }
missing=0
found() { [ "$mode" = env ] || say "  ok       $1"; }
lacks() { # PIECE, WHAT TO DO
  missing=$((missing + 1))
  say "  MISSING  $1"
  say "           $2"
}

chip="Intel"
# A shell under Rosetta calls itself x86_64, so the chip is asked for instead of uname -m.
[ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" != 1 ] || chip="Apple silicon"
[ "$mode" = env ] || say "Mac: macOS $(sw_vers -productVersion), $chip"

# (1) What only a person installs.
# /usr/bin/git and python3 of a Mac without the command line tools open a dialog when they run: ask xcode-select first.
clt=0
if ! xcode-select -p >/dev/null 2>&1; then
  lacks "Xcode command line tools (git, python3)" "Run: xcode-select --install   Then press Install in the window that opens."
elif ! git --version >/dev/null 2>&1 || ! python3 -c 'import venv' >/dev/null 2>&1; then
  lacks "Xcode command line tools: installed, but git or python3 does not run" "Open Xcode once and accept its licence, or run: xcode-select --install"
else
  clt=1
  found "Xcode command line tools"
fi

is_jdk17() { [ -x "$1/bin/java" ] && [ -x "$1/bin/jarsigner" ] && [[ "$("$1/bin/java" -version 2>&1)" == *'version "17.'* ]]; }
jdk="${JAVA_HOME:-/nonexistent}"
is_jdk17 "$jdk" || jdk="$(/usr/libexec/java_home -v 17 2>/dev/null || true)"
if is_jdk17 "${jdk:-/nonexistent}"; then
  found "JDK 17 ($jdk)"
else
  lacks "JDK 17 (Java)" "Install Temurin 17 for macOS from https://adoptium.net/temurin/releases/?version=17   A newer Java does not replace it."
fi

studio="In Android Studio: Tools > SDK Manager (or Settings > Languages & Frameworks > Android SDK)"
if [ ! -d "$sdk" ]; then
  lacks "Android SDK in $sdk" "Install Android Studio (https://developer.android.com/studio) and open it once. If your SDK is elsewhere, set ANDROID_HOME."
fi
sdk_piece() { # NAME, TEST FILE, WHERE IN ANDROID STUDIO
  if [ -e "$sdk/$2" ]; then found "$1"; else lacks "$1" "$studio > $3"; fi
}
details="SDK Tools, tick 'Show Package Details'"
sdk_piece "Android SDK Platform-Tools" platform-tools/adb "SDK Tools > Android SDK Platform-Tools"
sdk_piece "Android SDK Platform 36" "platforms/$PLATFORM/android.jar" "SDK Platforms, tick 'Show Package Details' > Android SDK Platform 36"
sdk_piece "Android SDK Build-Tools $BUILD_TOOLS_VERSION" "build-tools/$BUILD_TOOLS_VERSION/apksigner" "$details > Android SDK Build-Tools > $BUILD_TOOLS_VERSION"
if GITHUB_ENV="" ANDROID_HOME="$sdk" bash "$ROOT/scripts/ci/install-ndk.sh" --check >/dev/null 2>&1; then
  found "Android NDK $NDK_VERSION"
else
  lacks "Android NDK $NDK_VERSION (exactly this one)" "$studio > $details > NDK (Side by side) > $NDK_VERSION"
fi

# (2) What this script installs.
run_again="Run: bash scripts/mac/setup.sh   (it installs this by itself)"
version_is() { [ -x "$bin/$1" ] && [[ "$("$bin/$1" --version 2>/dev/null || true)" == *"$2"* ]]; }
python_ok() {
  version_is scons "v$SCONS_VERSION" && version_is gdformat "$GDTOOLKIT_VERSION" && version_is gdlint "$GDTOOLKIT_VERSION" &&
    version_is clang-format "$CLANG_FORMAT_VERSION"
}
if [ "$mode" = install ] && [ "$clt" = 1 ] && ! python_ok; then
  say "  ...      installing SCons, gdtoolkit and clang-format in $venv"
  rm -rf "$venv"
  mkdir -p "$bin"
  python3 -m venv "$venv" &&
    "$venv/bin/python3" -m pip install --quiet --disable-pip-version-check \
      "scons==$SCONS_VERSION" "gdtoolkit==$GDTOOLKIT_VERSION" "clang-format==$CLANG_FORMAT_VERSION" ||
    die 4 "SCons, gdtoolkit or clang-format could not be installed (is this Mac online?). Run the script again."
  for tool in scons gdformat gdlint clang-format; do ln -sf "$venv/bin/$tool" "$bin/$tool"; done
fi
python_tools="SCons $SCONS_VERSION, gdtoolkit $GDTOOLKIT_VERSION and clang-format $CLANG_FORMAT_VERSION"
if python_ok; then found "$python_tools"; else lacks "$python_tools" "$run_again"; fi

if [ "$mode" = install ] && [ "$clt" = 1 ]; then
  say "  ...      Godot $GODOT_VERSION and its Android templates (about 500 MB the first time)"
  GITHUB_PATH="" GODOT_HOME="$home/godot-$GODOT_VERSION" GODOT_BIN_DIR="$bin" TEMPLATES_DIR="$templates" \
    bash "$ROOT/scripts/ci/install-godot.sh" --android --android-source >/dev/null ||
    die 4 "Godot $GODOT_VERSION could not be installed (see above; is this Mac online?). Run the script again."
fi
if version_is godot "$GODOT_VERSION.stable" && [ -s "$templates/android_debug.apk" ] && [ -s "$templates/android_source.zip" ]; then
  found "Godot $GODOT_VERSION and its Android templates"
else
  lacks "Godot $GODOT_VERSION and its Android templates" "$run_again"
fi

# The alias and password are Android's public convention for debug keys.
if [ "$mode" = install ] && [ ! -s "$debug_key" ] && is_jdk17 "${jdk:-/nonexistent}"; then
  mkdir -p "$home"
  "$jdk/bin/keytool" -genkeypair -keystore "$debug_key" -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass android -keypass android -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1 ||
    die 4 "the key for debug APKs could not be made ($debug_key)"
fi
if [ -s "$debug_key" ]; then found "Key for debug APKs"; else lacks "Key for debug APKs" "$run_again"; fi

if [ "$missing" -gt 0 ]; then
  say ""
  say "mac-setup: $missing missing. Do what is written under each one, then run this script again."
  exit 1
fi
if [ "$mode" = env ]; then
  printf 'export %s=%q\n' JAVA_HOME "$jdk" ANDROID_HOME "$sdk" ANDROID_SDK_ROOT "$sdk" ANDROID_NDK_ROOT "$ndk" GODOT "$bin/godot"
  printf 'export PATH=%q:"$PATH"\n' "$bin"
  printf 'export GODOT_ANDROID_KEYSTORE_DEBUG_%s=%q\n' PATH "$debug_key" USER androiddebugkey PASSWORD android
  exit 0
fi
say ""
say "mac-setup: OK, this Mac can build the Android app. In each new Terminal window, from the project folder, first run:"
say "  eval \"\$(bash scripts/mac/setup.sh --env)\""
