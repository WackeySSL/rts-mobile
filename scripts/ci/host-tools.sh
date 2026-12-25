#!/usr/bin/env bash
# What differs between a Linux and a Mac host for the Android build (row 287, MAC1). Sourced by the scripts on that
# path, never run by itself; on Linux every value is what those scripts used before. Bash 3.2 compatible.
#   HOST_OS            uname -s: Linux or Darwin
#   HOST_NDK_PREBUILT  the folder of the NDK's tools below toolchains/llvm/prebuilt. It is darwin-x86_64 on an Apple
#                      silicon Mac too: Google ships universal binaries under that one name.
#   sha256sum          a function around the Mac's shasum, only where the host has no such command
#   host_readelf       readelf (binutils), on a Mac the llvm-readelf of $ANDROID_NDK_ROOT: a Mac has no readelf
#   godot_data_dir     Godot's data folder. The Mac editor reads no XDG variable (OS_MacOS::get_data_path)
#   without_mac_kernel_errors  a filter for Godot's log. There is no kernels library for the Mac editor, so on a Mac it
#                      logs exactly these three lines for the .gdextension and goes on with the GDScript twins. Whole
#                      lines only: any other error stays. On Linux nothing is filtered.
HOST_OS="$(uname -s)"
case "$HOST_OS" in
  Darwin) HOST_NDK_PREBUILT="darwin-x86_64" ;;
  *) HOST_NDK_PREBUILT="linux-x86_64" ;;
esac

if ! command -v sha256sum >/dev/null 2>&1 && command -v shasum >/dev/null 2>&1; then
  sha256sum() { shasum -a 256 "$@"; }
fi

host_readelf() {
  if [ "$HOST_OS" = Darwin ]; then
    echo "${ANDROID_NDK_ROOT:-/nonexistent}/toolchains/llvm/prebuilt/$HOST_NDK_PREBUILT/bin/llvm-readelf"
  else
    echo readelf
  fi
}

godot_data_dir() {
  if [ "$HOST_OS" = Darwin ]; then
    echo "$HOME/Library/Application Support/Godot"
  else
    echo "${XDG_DATA_HOME:-$HOME/.local/share}/godot"
  fi
}

without_mac_kernel_errors() {
  if [ "$HOST_OS" = Darwin ]; then
    grep -v -x -E \
      -e 'ERROR: No GDExtension library found for current OS and architecture \(macos\.(arm64|x86_64)\) in configuration file: res://native/sim_kernels\.gdextension' \
      -e "ERROR: GDExtension dynamic library not found: 'res://native/sim_kernels\\.gdextension'\\." \
      -e "ERROR: Error loading extension: 'res://native/sim_kernels\\.gdextension'\\." || true
  else
    cat
  fi
}
