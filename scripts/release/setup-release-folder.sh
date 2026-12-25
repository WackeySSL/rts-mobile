#!/usr/bin/env bash
# Make the private folder of the Play release, once, on the owner's Mac (row 288, ADR 0040): the folder, the upload key,
# its password in the Keychain, the AdMob App ID and the ad units. Run it in Terminal by hand; scripts/release/
# release-folder.sh names the folder and its files. What is there already is kept: to change an ID, delete app_id or
# ad_ids.cfg in the folder and run it again. The key is never replaced.
# Nothing typed here is shown, and the only value it prints is the fingerprint of the upload certificate, which is public.
#   The password goes into the Keychain through the Mac's own prompt, never as an argument. The item trusts no program, so
#   the Mac asks at every use: choose Allow, never Always Allow.
#   The ad units may wait (press Enter): an internal build does not need them, a release build does.
# Usage: bash scripts/release/setup-release-folder.sh
# Exit:  0 the folder is ready, 1 a step failed, 2 usage error, not a Mac or a Claude session, 3 the folder's place or
#        rights are not right. Bash 3.2 compatible.
case "$-" in
  *x*)
    { set +x; } 2>/dev/null
    echo "setup-release-folder: not under bash -x: a trace would show what you type" >&2
    exit 2
    ;;
esac
set -euo pipefail
umask 077
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=scripts/ci/host-tools.sh
. "$ROOT/scripts/ci/host-tools.sh"
# shellcheck source=scripts/release/release-folder.sh
. "$ROOT/scripts/release/release-folder.sh"

die() {
  local code="$1"
  shift
  echo "setup-release-folder: $*" >&2
  exit "$code"
}
[ $# -eq 0 ] || die 2 "usage: bash scripts/release/setup-release-folder.sh"
[ "$HOST_OS" = Darwin ] || die 2 "this script is for the owner's Mac"
[ -z "${CLAUDECODE:-}" ] || die 2 "a person runs this in Terminal, not a Claude session"
env_lines="$(bash "$ROOT/scripts/mac/setup.sh" --env)" || die 1 "this Mac lacks a build tool (bash scripts/mac/setup.sh says which)"
eval "$env_lines"
keytool="$JAVA_HOME/bin/keytool"
[ -x "$keytool" ] || die 1 "keytool is missing in $JAVA_HOME"

problem="$(place_problem "$RELEASE_DIR" "$ROOT")"
[ -z "$problem" ] || die 3 "the folder $RELEASE_DIR $problem (TREADLINE_RELEASE_DIR names another)"
[ -e "$RELEASE_DIR" ] || mkdir "$RELEASE_DIR"
problem="$(private_problem "$RELEASE_DIR" drwx------)"
[ -z "$problem" ] || die 3 "the folder $RELEASE_DIR $problem"
# build-play.sh empties work/ and tmp/ in this folder, so a new one may not hold anything of somebody's own.
if [ ! -e "$RELEASE_DIR/upload-key.p12" ]; then
  other="$(find "$RELEASE_DIR" -mindepth 1 -maxdepth 1 ! -name builds ! -name .DS_Store | head -n 1)"
  [ -z "$other" ] || die 3 "the folder $RELEASE_DIR holds other files already ($(basename "$other")); name a new folder in TREADLINE_RELEASE_DIR"
fi
mkdir -p "$RELEASE_DIR/builds"

answer=""
ask() { # PROMPT: one line into $answer, not shown while it is typed or pasted
  answer=""
  printf '%s' "$1" >&2
  read -r -s answer || true
  echo >&2
  answer="$(tr -d '[:space:]' <<<"$answer")"
}
publisher=""
ask_id() { # WHAT SEPARATOR EMPTY-ALLOWED: a valid AdMob ID into $answer, or nothing
  local try
  for try in 1 2 3; do
    ask "$1 (paste it, it is not shown): "
    if [ -z "$answer" ] && [ "$3" = 1 ]; then return 0; fi
    if ! [[ "$answer" =~ ^ca-app-pub-([0-9]{16})$2[0-9]{10}$ ]]; then
      echo "  that is not of the form ca-app-pub-(16 digits)$2(10 digits)" >&2
    elif [ "${BASH_REMATCH[1]}" = 3940256099942544 ]; then
      echo "  that is one of Google's test IDs" >&2
    elif [ -n "$publisher" ] && [ "${BASH_REMATCH[1]}" != "$publisher" ]; then
      echo "  that belongs to another AdMob account than the App ID" >&2
    else
      publisher="${BASH_REMATCH[1]}"
      return 0
    fi
  done
  die 1 "$1: no valid answer; run the script again when you have it (AdMob, Apps, App settings / Ad units)"
}

# (1) The upload key and its password.
item_there() { security find-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEY_ALIAS" >/dev/null 2>&1; }
give_up() { # MESSAGE: a half-made key is worse than none
  security delete-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEY_ALIAS" >/dev/null 2>&1 || true
  die 1 "$1; nothing is kept, run the script again"
}
if [ -e "$RELEASE_DIR/upload-key.p12" ]; then
  [ -s "$RELEASE_DIR/upload-cert.sha256" ] || die 1 "there is an upload-key.p12 but no upload-cert.sha256 beside it"
  item_there || die 1 "there is an upload-key.p12, but its password is not in the Keychain (security add-generic-password -s \"$KEYCHAIN_SERVICE\" -a $KEY_ALIAS -T \"\" -w asks for it)"
  echo "The upload key is there already and is kept."
else
  ! item_there || die 1 "the Keychain has an item '$KEYCHAIN_SERVICE', but the folder has no key: put the key's backup back, or delete the item in Keychain Access if no bundle was ever uploaded"
  cat <<TEXT
Choose a password for the upload key: at least 12 characters, only a-z, A-Z, 0-9 and plain signs.
Write it down in your password manager first. You type it three times: twice for the Keychain, once for the key.
TEXT
  security add-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEY_ALIAS" -T "" -w || die 1 "the Keychain did not take the password"
  printf 'Once more, for the key: ' >&2
  typed=""
  read -r -s typed || true
  echo >&2
  echo "The Mac now asks whether 'security' may use the password: choose Allow, never Always Allow."
  stored="$(security find-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEY_ALIAS" -w)" || give_up "the password could not be read back"
  # The Keychain gives a password with other letters back in another form, so this catches those too.
  [ "$typed" = "$stored" ] || give_up "the passwords differ, or hold a letter outside a-z"
  [ "${#typed}" -ge 12 ] || give_up "the password is shorter than 12 characters"
  # The key is made in a scratch folder of its own inside the private one, and moved into place when it can be read.
  scratch="$(mktemp -d "$RELEASE_DIR/new-key.XXXXXX")"
  key="$scratch/key.p12"
  drop_scratch() {
    [ ! -e "$key" ] || unlink "$key"
    [ ! -d "$scratch" ] || rmdir "$scratch"
  }
  trap drop_scratch EXIT
  "$keytool" -genkeypair -keystore "$key" -storetype PKCS12 -alias "$KEY_ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Treadline upload, O=AppCode ApS, C=DK" -storepass:file /dev/fd/3 3< <(printf '%s\n' "$typed") >/dev/null 2>&1 </dev/null ||
    give_up "keytool could not make the key"
  found="$(LC_ALL=C "$keytool" -J-Duser.language=en -list -v -keystore "$key" -alias "$KEY_ALIAS" -storepass:file /dev/fd/3 3< <(printf '%s\n' "$typed") 2>/dev/null </dev/null |
    sed -n 's/^[[:space:]]*SHA256: *//p')"
  typed=""
  stored=""
  [[ "$found" =~ ^([0-9A-F]{2}:){31}[0-9A-F]{2}$ ]] || give_up "the new key could not be read"
  echo "$found" >"$RELEASE_DIR/upload-cert.sha256"
  mv "$key" "$RELEASE_DIR/upload-key.p12"
fi

# (2) The IDs.
if [ -e "$RELEASE_DIR/app_id" ]; then
  echo "The App ID is there already and is kept."
  [[ "$(cat "$RELEASE_DIR/app_id")" =~ ^ca-app-pub-([0-9]{16})~[0-9]{10}$ ]] || die 1 "app_id in the folder is not an AdMob App ID; delete it and run the script again"
  publisher="${BASH_REMATCH[1]}"
else
  ask_id "AdMob App ID, with a ~" "~" 0
  printf '%s\n' "$answer" >"$RELEASE_DIR/app_id"
fi
if [ -e "$RELEASE_DIR/ad_ids.cfg" ]; then
  while IFS= read -r unit; do
    [ "${unit%%/*}" = "ca-app-pub-$publisher" ] || die 1 "the ad units in ad_ids.cfg belong to another AdMob account than the App ID; delete the wrong file and run the script again"
  done < <(grep -o 'ca-app-pub-[0-9]*/[0-9]*' "$RELEASE_DIR/ad_ids.cfg" || true)
  echo "The ad units are there already and are kept."
else
  units="[units]"$'\n'
  seen=" "
  for kind in banner interstitial rewarded; do
    ask_id "Ad unit '$kind', with a / (Enter: later)" "/" 1
    [ -n "$answer" ] || { units=""; break; }
    case "$seen" in *" $answer "*) die 1 "the $kind unit is the same as an earlier one; run the script again" ;; esac
    seen="$seen$answer "
    units="$units"$'\n'"$kind=\"$answer\""
  done
  if [ -n "$units" ]; then
    printf '%s\n' "$units" >"$RELEASE_DIR/ad_ids.cfg"
  else
    echo "No ad units yet: internal builds work, a release build waits for them (run this script again)."
  fi
fi

cat <<TEXT

The folder $RELEASE_DIR is ready.
Fingerprint of the upload certificate (SHA-256, public):
  $(cat "$RELEASE_DIR/upload-cert.sha256")

BEFORE THE FIRST UPLOAD: copy $RELEASE_DIR/upload-key.p12 to a USB stick or another place that is not this Mac, and
check that its password is in your password manager. Without both, a new key has to be asked for at Google.
Next: bash scripts/release/build-play.sh --channel internal
TEXT
