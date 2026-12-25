#!/usr/bin/env bash
# Export the Android debug APK (no Gradle, arm64 only, ADR 0005) and check the result. Godot exits
# 0 after export configuration errors, so the log is scanned and the APK is inspected.
# Usage: bash scripts/export-android.sh [--release | --aab] [--out DIR]
#        bash scripts/export-android.sh --aab [--unsigned] [--channel internal|release --app-id-file FILE [--ad-ids FILE]]
#   --release  the perf APK of the gate instead (P51r, ADR 0012 section 4): preset "Android perf" (custom
#              feature dev_menu), --export-release, the release template and the release keystore variables,
#              the library entry android.release.arm64 and build/android/rts-mobile-perf-release.apk. Three
#              more checks: aapt2 dump badging shows no application-debuggable, the pack holds the dev_menu
#              feature and the engine library is the release template's. Its package is dk.appcode.rts.perf, so it
#              installs beside the debug APK (ADR 0006). Nothing else changes.
#   --aab      the Play bundle instead (P410c, ADR 0040 sections 1, 2 and 4): preset "Android internal" (Gradle build,
#              AAB, package dk.appcode.rts, custom feature play, the AdMob plugin), --export-release, the release
#              template's library and keystore variables, build/android/rts-mobile-internal.aab. It runs
#              scripts/ci/install-android-plugins.sh, enables the AdMob plugin for this run only (an [editor_plugins]
#              section appended to project.godot), installs the Gradle build template (godot
#              --install-android-build-template over a fresh android/build, from the android_source.zip that
#              install-godot.sh --android-source pins) and exports with the plugin's default App ID, which is Google's
#              test App ID (never a real one). project.godot and export_presets.cfg are backed up first and put back
#              on every exit (an EXIT trap); a diff of what the run wrote into them is printed. The APK checks give
#              way to scripts/ci/check-aab.sh. Cannot be combined with --release.
#   --unsigned with --aab only: the bundle comes out unsigned (package/signed=false for this run) and no keystore
#              variable is needed or passed on. Godot hands a keystore's password to Gradle on a command line, so
#              scripts/release/build-play.sh signs the bundle itself (row 288, ADR 0040).
#   --channel, --app-id-file, --ad-ids, --version-code, --version-name  with --aab only, handed to check-aab.sh, which holds the rules. This script
#              writes none of them: the caller did (scripts/release/write-play-config.sh).
#              FILE is an absolute path.
#   Every ad ID in the log and in the diffs of this run is printed as ca-app-pub-(hidden), Google's test ones excepted.
#   --out DIR  output directory (default: build/android), relative to the repository root and
#              build/ or below.
# Env:   GODOT=<binary> (default: godot). Must be version 4.7.2.stable.
#        JAVA_HOME (JDK 17) and ANDROID_HOME (SDK with platform-tools and build-tools 36.x).
#        GODOT_ANDROID_KEYSTORE_DEBUG_{PATH,USER,PASSWORD}: the debug keystore, all three
#        (with --release or --aab: GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}, a key generated for the run).
# Needs: version.txt and android_debug.apk (--release: android_release.apk; --aab: android_source.zip) in the Godot
#        export_templates/4.7.2.stable folder (scripts/ci/install-godot.sh --android, --android-release or
#        --android-source), the Android library of the export mode (entry android.debug.arm64 of
#        native/sim_kernels.gdextension, android.release.arm64 with --release or --aab; scripts/build-native.sh --platform android --arch arm64
#        --target template_debug (template_release) builds it), docs/licenses/godot-<version>/
#        {LICENSE,COPYRIGHT}.txt, docs/licenses/llvm-libc++/LICENSE.TXT and the godot-cpp licence that
#        scripts/ci/godot-cpp-notice.sh prints (the licence notices written next to the APK;
#        export-web.sh writes the same notice text, ADR 0005 section 5), the OFL.txt of every font folder
#        under assets/art/fonts/ (scripts/ci/font-notice.sh prints them into the same notice, P118b), and
#        readelf and nm (binutils, or the NDK's llvm tools) for scripts/ci/check-android-elf.sh. A Mac needs
#        ANDROID_NDK_ROOT for them (scripts/mac/setup.sh prints the whole environment). --aab also
#        needs the Android SDK for Gradle and unzip, jarsigner, curl (bundletool) for scripts/ci/check-aab.sh.
# Exit:  0 ok
#        1 export failed, an error in this run's log, a check of the APK failed (the packed library
#          is not the bytes CI built, libc++_shared.so is missing, the ELF or libc++ symbol checks
#          fail), the APK lacks the OFL.txt of a font folder (the preset's include_filter, P118b), or a
#          licence notice source (a font folder's OFL.txt too) is missing or empty; with --aab also: a check of
#          scripts/ci/check-aab.sh failed, project.godot already has an [editor_plugins] section, or it differs from
#          HEAD after the restore
#        2 usage error, or --out not under build/
#        3 Godot missing or not 4.7.2.stable
#        4 export template, Android library, JDK 17 or Android SDK piece missing (the message names each)
#        5 keystore variables of the export mode incomplete or the keystore file missing
# Success prints "export-android: OK <dir>/rts-mobile-debug.apk" (rts-mobile-perf-release.apk with --release,
# rts-mobile-internal.aab with --aab).
# A cloud session has no Android SDK and ends with exit 4 until scripts/cloud/install-android.sh has run (it
# prints the environment and the command to use).
# CI (the android-debug-apk job) is the test bed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$(pwd -P)"
# shellcheck source=scripts/ci/host-tools.sh
. scripts/ci/host-tools.sh

GODOT="${GODOT:-godot}"
GODOT_VERSION="4.7.2.stable"
# --export-debug packs the android.debug.arm64 entry of the generated .gdextension (ADR 0013 section 10);
# --release (P51r) exports the preset "Android perf" with --export-release and packs android.release.arm64.
EXPORT_MODE="debug"
PRESET="Android"
BUILD_LABEL="debug"
PATTERN='SCRIPT ERROR|^ERROR:|Parse Error'
PACKAGE="dk.appcode.rts.dev"
APK_NAME="rts-mobile-debug.apk"
AAB=0
UNSIGNED=0
CHANNEL=""
aab_check_args=()
RELEASE_FLAG=0
NOTICE_NAME="THIRD_PARTY_LICENSES.txt"
LICENSE_DIR="docs/licenses/godot-${GODOT_VERSION%.stable}"
# Every APK ships the template's libc++_shared.so (LLVM libc++, Apache-2.0 WITH LLVM-exception),
# which Godot's COPYRIGHT.txt does not name. Its upstream licence file sits in LIBCXX_DIR, from the
# LLVM tag below (docs/licenses/llvm-libc++/README.md says why that tag). export-web.sh holds the
# same tag and the same notice text.
LIBCXX_DIR="docs/licenses/llvm-libc++"
LIBCXX_TAG="llvmorg-21.1.0"

die() {
  local code="$1"
  shift
  echo "export-android: $*" >&2
  exit "$code"
}

# A bundle of a Play channel carries AppCode's own App ID and units: no log line and no diff may show them.
hide_ids() { LC_ALL=C sed -E -e 's/ca-app-pub-(3940256099942544)/ca-app-pub_\1/g' -e 's/ca-app-pub-[0-9]+([~/][0-9]+)?/ca-app-pub-(hidden)/g' -e 's/ca-app-pub_/ca-app-pub-/g'; }

out="build/android"
while [ $# -gt 0 ]; do
  case "$1" in
    --release)
      EXPORT_MODE="release"
      RELEASE_FLAG=1
      PRESET="Android perf"
      BUILD_LABEL="perf (release template)"
      PACKAGE="dk.appcode.rts.perf"
      APK_NAME="rts-mobile-perf-release.apk"
      shift
      ;;
    --aab)
      AAB=1
      EXPORT_MODE="release"
      PRESET="Android internal"
      BUILD_LABEL="internal (AAB, Gradle build, AdMob test App ID)"
      PACKAGE="dk.appcode.rts"
      APK_NAME="rts-mobile-internal.aab"
      shift
      ;;
    --unsigned)
      UNSIGNED=1
      aab_check_args+=(--unsigned)
      shift
      ;;
    --channel | --app-id-file | --ad-ids | --version-code | --version-name)
      [ $# -ge 2 ] && [ -n "$2" ] || die 2 "$1 needs a value"
      case "$1:$2" in
        --channel:internal | --channel:release) CHANNEL="$2" ;;
        --channel:*) die 2 "unknown channel '$2'" ;;
        --version-*:* | *:/*) ;;
        *) die 2 "$1 needs an absolute path" ;;
      esac
      aab_check_args+=("$1" "$2")
      shift 2
      ;;
    --out)
      [ $# -ge 2 ] && [ -n "$2" ] || die 2 "--out needs a directory"
      out="${2%/}"
      shift 2
      ;;
    *) die 2 "unknown argument '$1' (usage: bash scripts/export-android.sh [--release | --aab] [--out DIR])" ;;
  esac
done
[ "$AAB" = 0 ] || [ "$RELEASE_FLAG" = 0 ] || die 2 "--release and --aab cannot be combined"
[ "$AAB" = 1 ] || [ "${#aab_check_args[@]}" = 0 ] || die 2 "--unsigned, --channel, the ID files and the versions need --aab"
[ -z "$CHANNEL" ] || BUILD_LABEL="$CHANNEL (AAB, Gradle build)"
case "$out" in
  *..*) die 2 "--out '$out' contains '..'" ;;
  build | build/*) ;;
  *) die 2 "--out '$out' must be build/ or below, relative to the repository root" ;;
esac
out_abs="$ROOT/$out"

# (1) Godot present and exactly the pinned version.
command -v "$GODOT" >/dev/null 2>&1 || die 3 "GODOT MISSING: '$GODOT' is not on PATH (set GODOT=/path/to/godot)"
version="$("$GODOT" --version 2>/dev/null | head -n 1 | cut -d. -f1-4 || true)"
[ "$version" = "$GODOT_VERSION" ] || die 3 "needs Godot ${GODOT_VERSION}, '$GODOT' reports '${version:-nothing}'"

# (2) Template and toolchain. A runner image change must fail here, loudly, not sign with an
# unexpected tool (ADR 0005 section 3).
template_dir="$(godot_data_dir)/export_templates/${GODOT_VERSION}"
missing=""
template_file="android_${EXPORT_MODE}.apk"
[ "$AAB" = 0 ] || template_file="android_source.zip" # the Gradle build template (install-godot.sh --android-source)
for name in version.txt "$template_file"; do
  [ -s "$template_dir/$name" ] || missing="$missing; template $template_dir/$name"
done
native_entry="$(sed -n "s|^android\.${EXPORT_MODE}\.arm64 = \"res://\(.*\)\"\$|\1|p" native/sim_kernels.gdextension 2>/dev/null || true)"
[ -s "${native_entry:-/nonexistent}" ] ||
  missing="$missing; the Android ${EXPORT_MODE} library (${native_entry:-no android.${EXPORT_MODE}.arm64 entry in native/sim_kernels.gdextension}): bash scripts/build-native.sh --platform android --arch arm64 --target template_${EXPORT_MODE}"
java_version="$("${JAVA_HOME:-/nonexistent}/bin/java" -version 2>&1 || true)"
grep -q 'version "17\.' <<<"$java_version" || missing="$missing; JDK 17 (JAVA_HOME='${JAVA_HOME:-}')"
[ -x "${ANDROID_HOME:-/nonexistent}/platform-tools/adb" ] || missing="$missing; \$ANDROID_HOME/platform-tools/adb (ANDROID_HOME='${ANDROID_HOME:-}')"
for tool in apksigner aapt2; do
  [ "$AAB" = 0 ] || break # the bundle is signed by Gradle and read by bundletool (scripts/ci/check-aab.sh)
  found=""
  for dir in "${ANDROID_HOME:-/nonexistent}"/build-tools/36.*; do
    if [ -x "$dir/$tool" ]; then found="$dir"; fi
  done
  [ -n "$found" ] || missing="$missing; \$ANDROID_HOME/build-tools/36.*/$tool"
done
# A Mac has no readelf and nm: the checks at the end need the NDK's, so their absence is told now.
[ "$HOST_OS" != Darwin ] || [ -x "$(host_readelf)" ] || missing="$missing; the Android NDK's llvm-readelf (ANDROID_NDK_ROOT='${ANDROID_NDK_ROOT:-}')"
if [ "$AAB" = 1 ] && [ -s "$template_dir/android_source.zip" ]; then
  # The pin lives in install-godot.sh, which verifies it when it fetches the template; checked again here, because
  # the Gradle template is the one thing of the build that is unpacked into the project.
  source_sum="$(sed -n 's/^ANDROID_SOURCE_SUM="\([0-9a-f]\{64\}\)  android_source\.zip"$/\1/p' scripts/ci/install-godot.sh)"
  [ -n "$source_sum" ] || die 1 "scripts/ci/install-godot.sh has no ANDROID_SOURCE_SUM line"
  [ "$(sha256sum <"$template_dir/android_source.zip" | cut -d' ' -f1)" = "$source_sum" ] ||
    die 4 "$template_dir/android_source.zip is not the pinned Gradle template (bash scripts/ci/install-godot.sh --android-source)"
fi
[ -z "$missing" ] || die 4 "missing${missing#;}"

# (3) The keystore of the export mode (all three variables, and the file). The values are never printed.
# --unsigned needs none, and Godot must not see one either.
keystore_var="GODOT_ANDROID_KEYSTORE_$(tr '[:lower:]' '[:upper:]' <<<"$EXPORT_MODE")"
if [ "$UNSIGNED" = 1 ]; then
  unset "${keystore_var}_PATH" "${keystore_var}_USER" "${keystore_var}_PASSWORD"
else
  for name in "${keystore_var}_PATH" "${keystore_var}_USER" "${keystore_var}_PASSWORD"; do
    [ -n "${!name:-}" ] || die 5 "$name is not set (path, user and password must all be set)"
  done
  keystore_file="${keystore_var}_PATH"
  [ -s "${!keystore_file}" ] || die 5 "the $EXPORT_MODE keystore file is missing or empty"
fi

# (4) Fresh output folder. build/.gdignore keeps the next import away from the exported files.
apk="$out_abs/$APK_NAME"
mkdir -p "$out_abs"
: >"$ROOT/build/.gdignore"
rm -f "$apk" "$apk.idsig" "$out_abs/$NOTICE_NAME"

# One EXIT trap for the whole run: the scratch folder of the library checks, and (--aab) the two project files the
# plugin or Godot may rewrite. They are copied into a private folder first and put back on every exit. The diff of
# what the run wrote is printed before the restore; a restored project.godot that differs from HEAD (a clean file
# before the run) fails the run, which a working restore only lets happen through a bug of this script.
in_git=0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && in_git=1
work=""
mac_home=""
bdir=""
project_was_clean=0
restore_files() { # idempotent
  [ -n "$bdir" ] || return 0
  local f rc=0
  for f in project.godot export_presets.cfg; do
    if ! cmp -s "$f" "$bdir/$f.run"; then
      echo "export-android: the run rewrote $f (the AdMob plugin saves its settings into project.godot). Diff of the original against the file the run left:"
      diff "$bdir/$f.orig" "$f" | hide_ids | head -n 40 || true
    fi
    cp -p "$bdir/$f.orig" "$f" || rc=1
  done
  rm -rf "$bdir"
  bdir=""
  if [ "$rc" = 0 ] && [ "$project_was_clean" = 1 ] && ! git diff --quiet HEAD -- project.godot export_presets.cfg; then
    echo "export-android: project.godot or export_presets.cfg differs from HEAD after the restore" >&2
    git diff HEAD -- project.godot export_presets.cfg | hide_ids | head -n 20 >&2
    rc=1
  fi
  return "$rc"
}
cleanup() {
  local rc=$?
  restore_files || rc=1 # first: a scratch folder that something still writes to must not keep it from running
  [ -z "$work" ] || rm -rf "$work" || true
  # A Godot helper may still be writing there right after the run: a second try, then say where it lies.
  [ -z "$mac_home" ] || rm -rf "$mac_home" 2>/dev/null || { sleep 2 && rm -rf "$mac_home"; } ||
    echo "export-android: could not delete the run's temporary folder $mac_home (it holds no key and no password)" >&2
  exit "$rc"
}
trap cleanup EXIT

# (4b) --aab: the AdMob plugin, for this run only (ADR 0040 section 2). Its Android libraries are installed by pin,
# and the plugin is enabled by an [editor_plugins] section appended to project.godot (the committed file has none, so
# the other presets export without a plugin).
if [ "$AAB" = 1 ]; then
  bash scripts/ci/install-android-plugins.sh || die 1 "the AdMob plugin's Android libraries could not be installed (install-android-plugins.sh)"
  ! grep -q '^\[editor_plugins\]' project.godot ||
    die 1 "project.godot already has an [editor_plugins] section (the committed file has none); remove it (git checkout -- project.godot) and rerun; --aab adds it itself"
  [ "$in_git" = 0 ] || [ -n "$(git status --porcelain -- project.godot export_presets.cfg)" ] || project_was_clean=1
  # The copies can hold a real App ID, so they go where the caller's TMPDIR says: a Mac's mktemp reads it only from a
  # template (build-play.sh points it into the private folder).
  made="$(mktemp -d "${TMPDIR:-/tmp}/export-android-files.XXXXXX")"
  cp -p project.godot "$made/project.godot.orig" && cp -p export_presets.cfg "$made/export_presets.cfg.orig" ||
    { rm -rf "$made"; die 1 "could not back up project.godot and export_presets.cfg"; }
  printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/admob/plugin.cfg")\n' >>project.godot
  bdir="$made" # set only now: from here the trap restores the files
  if [ "$UNSIGNED" = 1 ]; then
    # package/signed of this preset only: the lines from its [preset.N.options] header to the next header.
    awk -v name="name=\"$PRESET\"" '
      /^\[/ { if ($0 !~ /\.options\]$/) mine = 0; options = ($0 ~ /\.options\]$/) }
      $0 == name && !options { mine = 1 }
      mine && options && $0 == "package/signed=true" { print "package/signed=false"; next }
      { print }' "$made/export_presets.cfg.orig" >export_presets.cfg
    [ "$(diff "$made/export_presets.cfg.orig" export_presets.cfg | grep -c '^>' || true)" = 1 ] ||
      die 1 "export_presets.cfg has no package/signed=true in the preset '$PRESET' (--unsigned switches it off for this run)"
  fi
  cp -p project.godot "$made/project.godot.run" && cp -p export_presets.cfg "$made/export_presets.cfg.run"
  # A stale android/build (another template version) must never be used: Godot unpacks a fresh one below.
  rm -rf android/build android/.build_version
fi

# (5) Import (a fresh checkout has no .godot/) and export, after seeding the extension list (ADR 0013
# section 9). The log of this run only is scanned.
bash scripts/seed-extension-list.sh
log="$(mktemp -t export-android.XXXXXX)"
# Godot takes JAVA_HOME and ANDROID_HOME only into editor settings that do not exist yet, and on a Mac those lie in the
# home folder of a person who may use the editor (no XDG variable moves them). So on a Mac Godot gets a home folder of
# its own for this run, with a link to the installed templates: the person's settings are neither used nor changed.
# Gradle and the Android tools keep their usual folders.
godot_env=()
if [ "$HOST_OS" = Darwin ]; then
  mac_home="$(mktemp -d)"
  mkdir -p "$mac_home/Library/Application Support/Godot" "$mac_home/Library/Caches"
  ln -s "$(dirname "$template_dir")" "$mac_home/Library/Application Support/Godot/export_templates"
  godot_env=(env "HOME=$mac_home" "GRADLE_USER_HOME=${GRADLE_USER_HOME:-$HOME/.gradle}" "ANDROID_USER_HOME=${ANDROID_USER_HOME:-$HOME/.android}")
fi
run_godot() { ${godot_env[@]+"${godot_env[@]}"} "$GODOT" "$@"; }
set +e
# --aab: Godot unpacks the Gradle template first (the switch only works together with an export option).
export_args=()
[ "$AAB" = 0 ] || export_args=(--install-android-build-template)
{ run_godot --headless --path . --import && run_godot --headless --path . ${export_args[@]+"${export_args[@]}"} "--export-$EXPORT_MODE" "$PRESET" "$apk"; } 2>&1 | hide_ids | tee "$log"
status=${PIPESTATUS[0]}
set -e
hint=""
[ "$AAB" = 0 ] || hint=" (godotengine/godot#123712 is a 4.7.2 shutdown crash after an export with AdMob and gdUnit4 in the tree, ADR 0013: if the log ends in a crash after the bundle was written, report it)"
[ "$status" -eq 0 ] || die 1 "Godot export failed with exit code ${status} (log: $log)${hint}"

errors="$(grep -E "$PATTERN" "$log" | without_mac_kernel_errors || true)"
allow="$(grep -v -E '^[[:space:]]*(#|$)' scripts/verify-allowlist.txt || true)"
if [ -n "$allow" ]; then
  # An invalid regex makes grep -f exit 2 with no output, and an entry that matches the empty
  # string matches every line. Either would hide every error.
  allow_rc=0
  grep -E -f <(echo "$allow") /dev/null >/dev/null || allow_rc=$?
  [ "$allow_rc" -le 1 ] && ! grep -q -E -f <(echo "$allow") <<<"" ||
    die 1 "scripts/verify-allowlist.txt has an invalid entry (bad regex, or it matches an empty line)"
  errors="$(grep -v -E -f <(echo "$allow") <<<"$errors" | grep . || true)"
fi
if [ -n "$errors" ]; then
  echo "$errors" | head -n 20 >&2
  die 1 "Godot logged errors during the export (log: $log)"
fi

# (5b) A Mac's editor cannot load the kernels it packs, so nothing in its log would tell when a package lacks them, and
# the phone would run the slower GDScript twins without a word: the package must name the extension itself.
if [ "$HOST_OS" = Darwin ]; then
  unzip -p "$apk" '*assets/.godot/extension_list.cfg' 2>/dev/null | grep -qx 'res://native/sim_kernels.gdextension' ||
    die 1 "$out/$APK_NAME does not list res://native/sim_kernels.gdextension in assets/.godot/extension_list.cfg: the phone would not load the kernels"
fi

# (6) Licence notice: the same content as the web build's, with this build named in the header.
[ -s "$LICENSE_DIR/LICENSE.txt" ] && [ -s "$LICENSE_DIR/COPYRIGHT.txt" ] ||
  die 1 "licence notice sources in $LICENSE_DIR are missing or empty"
[ -s "$LIBCXX_DIR/LICENSE.TXT" ] || die 1 "licence notice source $LIBCXX_DIR/LICENSE.TXT is missing or empty"
# The fonts of the HUD are under the SIL Open Font License, which asks for the licence text with every copy
# (P118b). font-notice.sh finds every font folder and stops here when one has no OFL.txt; its list is what the
# APK check below looks for.
fonts_list="$(bash scripts/ci/font-notice.sh --list)" || die 1 "a font licence text is missing (scripts/ci/font-notice.sh says which)"
godot_tag="${GODOT_VERSION%.stable}-stable"
rule="--------------------------------------------------------------------------------"
{
  cat <<EOF
rts-mobile Android ${BUILD_LABEL} build: third-party licences
============================================

rts-mobile's own code is licensed under the MIT licence: see the file LICENSE in the
source repository.

rts-mobile's own art, audio and model data are Copyright (c) 2026 AppCode ApS, all rights
reserved: see the file assets/LICENSE.md in the source repository (ADR 0046).

This build runs on the Godot Engine ${godot_tag} (https://godotengine.org). Godot is
licensed under the MIT licence and bundles third-party components under their own
licences. Godot's LICENSE.txt and COPYRIGHT.txt for tag ${godot_tag} follow unchanged.

This build also contains LLVM libc++, the C++ standard library that the Godot export
template links (on Android it is the file libc++_shared.so). libc++ is licensed under
the Apache License v2.0 with LLVM Exceptions. Its libcxx/LICENSE.TXT for tag
${LIBCXX_TAG} follows unchanged.

This build also packs the fonts of its interface, which are licensed under the SIL Open Font
License. The OFL.txt of every font family follows unchanged, after Godot's notices.
EOF
  for source in LICENSE.txt COPYRIGHT.txt; do
    printf '\n%s\nGodot Engine %s: %s\n%s\n' "$rule" "$godot_tag" "$source" "$rule"
    cat "$LICENSE_DIR/$source"
  done
  bash scripts/ci/font-notice.sh
  printf '\n%s\nLLVM libc++ %s: LICENSE.TXT\n%s\n' "$rule" "$LIBCXX_TAG" "$rule"
  cat "$LIBCXX_DIR/LICENSE.TXT"
  bash scripts/ci/godot-cpp-notice.sh # the same section export-web.sh appends (ADR 0013 section 11)
} >"$out_abs/$NOTICE_NAME"

# (6b) --aab: the bundle is checked by scripts/ci/check-aab.sh (bundletool 1.18.3, jarsigner, libraries, 16 KB
# alignment, no test files, the manifest) and project.godot is back to its committed state before this run says OK.
if [ "$AAB" = 1 ]; then
  [ -s "$apk" ] || die 1 "$out/$APK_NAME is missing or empty (log: $log)"
  restore_files || die 1 "project.godot or export_presets.cfg was not restored (see above)"
  bash scripts/ci/check-aab.sh ${aab_check_args[@]+"${aab_check_args[@]}"} "$apk" "$native_entry" || die 1 "the bundle failed its checks (scripts/ci/check-aab.sh, above)"
  rm -f "$log"
  echo "export-android: OK $out/$APK_NAME"
  exit 0
fi

# (7) The APK. Godot picks the build-tools version (the one that equals the target SDK, 36.0.0 on
# the ubuntu-24.04 image). Its log names the apksigner it ran, and the checks use the same tools.
[ -s "$apk" ] || die 1 "$out/$APK_NAME is missing or empty (log: $log)"
signer="$(grep -m1 -E '^/.*/apksigner sign ' "$log" | cut -d' ' -f1 || true)"
case "$signer" in
  "$ANDROID_HOME"/build-tools/36.*/apksigner) ;;
  *) die 1 "Godot did not sign with an apksigner of \$ANDROID_HOME/build-tools/36.* (log says '${signer:-nothing}')" ;;
esac
listing="$(unzip -Z1 "$apk")"
grep -qx 'lib/arm64-v8a/libgodot_android.so' <<<"$listing" || die 1 "the APK lacks lib/arm64-v8a/libgodot_android.so"
other_abis="$(grep '^lib/' <<<"$listing" | grep -v '^lib/arm64-v8a/' || true)"
[ -z "$other_abis" ] || die 1 "the APK holds libraries for other ABIs (arm64-v8a only): $(head -n 3 <<<"$other_abis")"
# Project files sit under assets/. Without the boot scene there the next check proves nothing.
grep -qx 'assets/scenes/main.tscn.remap' <<<"$listing" || die 1 "the APK lacks assets/scenes/main.tscn.remap"
# The OFL.txt of every font folder travels in the APK too (P118b): all_resources does not export a .txt file, the
# preset's include_filter does, and a project file res://<path> is the APK entry assets/<path>.
while IFS= read -r ofl; do
  grep -Fxq -- "assets/$ofl" <<<"$listing" ||
    die 1 "the APK lacks assets/$ofl (the preset include_filter must name assets/art/fonts/*/OFL.txt, P118b; its OFL entries: $(grep -F OFL <<<"$listing" | head -n 3 | tr '\n' ' '))"
done <<<"$fonts_list"
test_files="$(grep -E '^assets/(tests|addons/gdUnit4)/' <<<"$listing" || true)"
[ -z "$test_files" ] || die 1 "the APK holds test files: $(head -n 3 <<<"$test_files")"
"$signer" verify --print-certs "$apk" || die 1 "apksigner verify failed"
manifest="$("$(dirname "$signer")/aapt2" dump xmltree --file AndroidManifest.xml "$apk")"
grep -q "package=\"$PACKAGE\"" <<<"$manifest" || die 1 "the manifest package is not $PACKAGE"
# Godot 4.7.2 maps the project's orientation 6 (sensor) to fullUser (13): the phone's sensor picks the orientation
# and auto-rotate off keeps the current one (ADR 0015 section 7).
grep -Eq 'screenOrientation\(0x0101001e\)=13$' <<<"$manifest" || die 1 "the manifest screenOrientation is not 13 (fullUser)"
grep -q 'android.permission.VIBRATE' <<<"$manifest" || die 1 "the manifest lacks the VIBRATE permission"

# (8) The kernels library (ADR 0013 section 10). The APK entry of the export mode holds the bytes CI built,
# the APK ships libc++_shared.so, and the packed copy passes the ELF and libc++ symbol checks. The template's
# own libraries are described with no verdict (ADR 0013 Context). Nothing here is faked: a missing piece fails.
abi_dir="lib/arm64-v8a"
native_packed="$abi_dir/$(basename "$native_entry")"
for name in "$native_packed" "$abi_dir/libc++_shared.so"; do
  grep -Fxq -- "$name" <<<"$listing" || die 1 "the APK lacks $name (its lib/ entries: $(grep '^lib/' <<<"$listing" | tr '\n' ' '))"
done
work="$(mktemp -d -t export-android-native.XXXXXX)"
unzip -q "$apk" "$native_packed" "$abi_dir/libc++_shared.so" "$abi_dir/libgodot_android.so" -d "$work"
cmp -s "$work/$native_packed" "$native_entry" ||
  die 1 "the APK's $native_packed is not the library CI built ($native_entry): sha256 $(sha256sum <"$work/$native_packed" | cut -d' ' -f1), built $(sha256sum <"$native_entry" | cut -d' ' -f1)"
bash scripts/ci/check-android-elf.sh describe "$work/$abi_dir/libgodot_android.so" "$work/$abi_dir/libc++_shared.so" || true
bash scripts/ci/check-android-elf.sh check "$work/$native_packed" "$work/$abi_dir/libc++_shared.so" ||
  die 1 "the packed $(basename "$native_entry") fails the ELF checks above"
echo "export-android: $native_packed is the library CI built, sha256 $(sha256sum <"$native_entry" | cut -d' ' -f1)"

# (9) --release only (P51r): the APK is what the gate measures. aapt2 dump badging lists application-debuggable for a
# debuggable manifest (its package line proves that the output is the APK's and not empty), and the manifest dump
# of (7) shows debuggable=true for one, so a change in either output format cannot hide it. The pack must hold the
# dev_menu custom feature, which opens the dev menu where OS.is_debug_build() is false: a plain grep for dev_menu would
# match file paths, so as in export-web.sh the feature list is read behind the _custom_features key of project.binary,
# the project settings as the APK packs them. The engine library must be the release template's, byte for byte.
if [ "$EXPORT_MODE" = release ]; then
  badging="$("$(dirname "$signer")/aapt2" dump badging "$apk")" || die 1 "aapt2 dump badging failed on the APK"
  grep -q "name='$PACKAGE'" <<<"$badging" || die 1 "aapt2 dump badging does not show the package $PACKAGE"
  ! grep -q 'application-debuggable' <<<"$badging" || die 1 "the APK is debuggable (aapt2 dump badging shows application-debuggable)"
  ! grep -Eq 'debuggable\(0x0101000f\)=.*(true|0xffffffff)' <<<"$manifest" || die 1 "the manifest is debuggable (aapt2 dump xmltree)"
  grep -qx 'assets/project.binary' <<<"$listing" || die 1 "the APK lacks assets/project.binary"
  # project.binary stores the key and then the value's 4-byte length, so strings joins that length to the key when it
  # is a printable byte (the 30-character list dev_menu,sim_kernels,perf_boot encodes as 40, '('): match the key as a
  # prefix. The value is the preset's comma list, so test each feature on its own line.
  features="$(unzip -p "$apk" assets/project.binary | strings | grep -A1 -E '^_custom_features' || true)"
  tr ',' '\n' <<<"$features" | grep -qx dev_menu || die 1 "the APK lacks the dev_menu custom feature (preset 'Android perf', custom_features)"
  unzip -p "$template_dir/android_release.apk" "$abi_dir/libgodot_android.so" | cmp -s - "$work/$abi_dir/libgodot_android.so" ||
    die 1 "the APK's libgodot_android.so is not the one of the release template ($template_dir/android_release.apk)"
  echo "export-android: release template confirmed: not debuggable, dev_menu packed, engine library is the template's"
fi

rm -f "$log"
echo "export-android: OK $out/$APK_NAME"
