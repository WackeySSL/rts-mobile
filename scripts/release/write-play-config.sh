#!/usr/bin/env bash
# Write what differs between the repository and a build for Google Play into a checkout made for that build (row 288,
# ADR 0040): the AdMob App ID into project.godot, the ad units as ad_ids.cfg, the version into the preset "Android
# internal". The caller removes the checkout or restores the files; this script only writes.
# No ID is printed or handed to another program as an argument: the shell itself reads and writes them.
# Usage: bash scripts/release/write-play-config.sh --tree DIR --app-id-file FILE [--ad-ids FILE]
#                                                  --version-code N --version-name X.Y.Z
#   --ad-ids is for the release channel. The internal channel has no ad_ids.cfg: the game then shows Google's test ads.
# Exit:  0 written, 1 the tree already holds one of these settings or a file is not usable, 2 usage error.
{ set +x; } 2>/dev/null # a trace would show the IDs
set -euo pipefail

die() {
  local code="$1"
  shift
  echo "write-play-config: $*" >&2
  exit "$code"
}

tree=""
app_id_file=""
ad_ids_file=""
code=""
name=""
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] && [ -n "$2" ] || die 2 "$1 needs a value"
  case "$1" in
    --tree) tree="$2" ;;
    --app-id-file) app_id_file="$2" ;;
    --ad-ids) ad_ids_file="$2" ;;
    --version-code) code="$2" ;;
    --version-name) name="$2" ;;
    *) die 2 "unknown argument '$1'" ;;
  esac
  shift 2
done
[ -n "$tree" ] && [ -n "$app_id_file" ] || die 2 "--tree and --app-id-file are needed"
# Google Play takes at most 2100000000.
[[ "$code" =~ ^[1-9][0-9]{0,8}$ ]] || die 2 "--version-code must be a whole number from 1 to 999999999"
[[ "$name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die 2 "--version-name must be X.Y.Z"

project="$tree/project.godot"
presets="$tree/export_presets.cfg"
[ -s "$project" ] && [ -s "$presets" ] || die 1 "$tree has no project.godot or export_presets.cfg"
! grep -q '^\[admob\]' "$project" || die 1 "project.godot already has an [admob] section"
[ ! -e "$tree/ad_ids.cfg" ] || die 1 "the tree already has an ad_ids.cfg"
[ -z "$ad_ids_file" ] || [ -s "$ad_ids_file" ] || die 1 "the --ad-ids file is missing or empty"
app_id="$(cat "$app_id_file" 2>/dev/null)" || die 1 "the App ID file cannot be read"
[[ "$app_id" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ]] || die 1 "the App ID file does not hold exactly one AdMob App ID"
if [ -n "$ad_ids_file" ]; then
  # Units of another AdMob account than the App ID's would show no ads, or pay somebody else.
  publisher="${app_id%%~*}"
  while IFS= read -r unit; do
    [ "${unit%%/*}" = "$publisher" ] || die 1 "an ad unit belongs to another AdMob account than the App ID"
  done < <(grep -o 'ca-app-pub-[0-9]*/[0-9]*' "$ad_ids_file" || true)
fi

# version/code and version/name of this preset only: its lines run from [preset.N] to the next [preset.M].
written="$(awk -v code="$code" -v name="$name" '
  /^\[preset\.[0-9]+\]$/ { mine = 0 }
  $0 == "name=\"Android internal\"" { mine = 1 }
  mine && /^version\/name=/ { next }
  mine && /^version\/code=/ { print "version/code=" code; print "version/name=\"" name "\""; next }
  { print }' "$presets")"
[ "$(grep -c -x -F "version/name=\"$name\"" <<<"$written" || true)" = 1 ] ||
  die 1 "export_presets.cfg has no single version/code line in the preset 'Android internal'"

umask 077
printf '%s\n' "$written" >"$presets"
printf '\n[admob]\n\ngeneral/android/app_id="%s"\n' "$app_id" >>"$project"
[ -z "$ad_ids_file" ] || cat "$ad_ids_file" >"$tree/ad_ids.cfg"
echo "write-play-config: version $name ($code), the App ID$([ -z "$ad_ids_file" ] || echo " and the ad units") written"
