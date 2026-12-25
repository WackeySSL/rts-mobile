#!/usr/bin/env bash
# The private folder of the Play release on the owner's Mac (row 288, ADR 0040): its place, its files and the rules it
# must meet. Sourced by build-play.sh and setup-release-folder.sh, never run by itself. Bash 3.2 compatible.
#   $TREADLINE_RELEASE_DIR (default ~/Treadline-Release) holds
#     app_id               the AdMob App ID, one line
#     ad_ids.cfg           the three ad units, as the game reads them (game/ads/AdIds.gd)
#     upload-key.p12       the upload key; its password is in the Mac's Keychain only
#     upload-cert.sha256   the fingerprint of the upload certificate (public)
#     builds.tsv, builds/  what was built: a line and a folder per signed bundle
#     work/, tmp/, run.pid only while a build runs
RELEASE_DIR="${TREADLINE_RELEASE_DIR:-$HOME/Treadline-Release}"
RELEASE_DIR="${RELEASE_DIR%/}"
KEY_ALIAS="upload"
KEYCHAIN_SERVICE="Treadline upload key"

# The problem with a file or folder that must be the user's own and closed to everybody else, or nothing.
private_problem() { # PATH WANTED-MODE (as ls prints it)
  local mode
  [ ! -L "$1" ] || { echo "is a symbolic link"; return 0; }
  [ -O "$1" ] || { echo "does not belong to you"; return 0; }
  mode="$(ls -ld "$1" | cut -c1-10)"
  [ "$mode" = "$2" ] || { echo "has the rights $mode, wanted $2 (chmod $([ -d "$1" ] && echo 700 || echo 600))"; return 0; }
  # On a Mac an access list can open a file that looks closed; ls -e prints one line per entry below the file's own.
  [ "$(ls -lde "$1" | wc -l | tr -d ' ')" = 1 ] || echo "has an access list (chmod -N removes it)"
}

# The problem with the folder's place, or nothing. REPO is the checkout the script runs from.
place_problem() { # DIR REPO
  local parent real
  case "$1" in
    /*) ;;
    *) echo "is not an absolute path"; return 0 ;;
  esac
  case "$1/" in *//* | */../* | */./*) echo "is not a plain path"; return 0 ;; esac
  parent="$(dirname "$1")"
  [ -d "$parent" ] || { echo "lies in $parent, which does not exist"; return 0; }
  real="$(cd "$parent" && pwd -P)/$(basename "$1")"
  case "$real/" in "$2"/*) echo "lies in the repository"; return 0 ;; esac
  [ ! -e "$1/.git" ] && ! git -C "$parent" rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "lies in a git repository"; return 0; }
  # iCloud Drive can hold Desktop and Documents too; the other two are where Dropbox, Google Drive and OneDrive live.
  local home_real place
  home_real="$(cd "$HOME" && pwd -P)"
  for place in "Library/Mobile Documents" Library/CloudStorage Desktop Documents Dropbox; do
    case "$real/" in "$home_real/$place"/*) echo "lies in ~/$place, which may be copied to a cloud"; return 0 ;; esac
  done
}
