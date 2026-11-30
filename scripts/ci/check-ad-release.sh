#!/usr/bin/env bash
# The ad release guard (plan row ADS1, modelled on R1's check-music-licence.sh). A Play release build
# must not ship the stand-ins of development: it fails while either of these holds.
#   1. `AdService._make_billing` can return the FakeBilling on the Play path: it must return the Play
#      Billing backend under `_is_admob_mode()` (the `play` feature, Android, the plugins present), and
#      FakeBilling may only follow that return as the fallback of the other builds.
#   2. The ad unit IDs the release workflow wrote (`ad_ids.cfg`, ADR 0039 section 9, ADR 0040 section
#      7) are Google's test units: the file is missing, a key (banner, interstitial, rewarded) is
#      missing or malformed (AdIds then falls back to its test unit), or a unit is one of AdIds'
#      TEST_* constants or sits under Google's test publisher.
# Which build is the Play release: the CALLER says so. Only the release workflow (Phase 7's
# release.yml, the one naming the `play-release` environment) runs this with `--channel release`,
# after `write-ad-ids.sh` and before it exports (tests/project/test_ad_release_guard.gd pins it).
# The internal-testing build (`Android internal`, real App ID with Google's test units, ADR 0040
# section 5) and debug builds keep test units and FakeBilling on purpose: `--channel internal` and
# `--channel debug` check nothing and exit 0. No channel given counts as release (fail closed).
# No ID value is printed, only the key and the reason.
# Usage: bash scripts/ci/check-ad-release.sh [--channel release|internal|debug] [--ad-ids PATH]
#                                            [--ad-service PATH] [--ad-ids-gd PATH]
# Exit:  0 cleared (or the channel is not the release), 1 blocked (each reason is named), 2 usage
#        error or an input that is missing or unreadable
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

channel="release"
ad_ids="ad_ids.cfg"
ad_service="game/ads/AdService.gd"
ad_ids_gd="game/ads/AdIds.gd"
usage() {
  echo "usage: bash scripts/ci/check-ad-release.sh [--channel release|internal|debug] [--ad-ids PATH] [--ad-service PATH] [--ad-ids-gd PATH]" >&2
  exit 2
}
while [ $# -gt 0 ]; do
  case "$1" in
    --channel | --ad-ids | --ad-service | --ad-ids-gd)
      [ $# -ge 2 ] || { echo "check-ad-release: $1 needs a value" >&2; exit 2; }
      case "$1" in
        --channel) channel="$2" ;;
        --ad-ids) ad_ids="$2" ;;
        --ad-service) ad_service="$2" ;;
        --ad-ids-gd) ad_ids_gd="$2" ;;
      esac
      shift 2
      ;;
    *) usage ;;
  esac
done

case "$channel" in
  release) ;;
  internal | debug)
    echo "check-ad-release: channel $channel keeps test units and the fake billing: nothing to check"
    exit 0
    ;;
  *)
    echo "check-ad-release: unknown channel '$channel'" >&2
    usage
    ;;
esac
[ -f "$ad_service" ] || { echo "check-ad-release: no AdService at $ad_service" >&2; exit 2; }
[ -f "$ad_ids_gd" ] || { echo "check-ad-release: no AdIds at $ad_ids_gd" >&2; exit 2; }

python3 -I - "$ad_service" "$ad_ids_gd" "$ad_ids" <<'PY'
import re
import sys

service_path, ids_gd_path, cfg_path = sys.argv[1:4]
GOOGLE_TEST_PUBLISHER = "3940256099942544"
UNIT = re.compile(r"^ca-app-pub-([0-9]{16})/[0-9]{10}$")
KEYS = ("banner", "interstitial", "rewarded")
problems = []


def read(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except OSError as error:
        print(f"check-ad-release: cannot read {path}: {error}", file=sys.stderr)
        sys.exit(2)


# 1. _make_billing: the body of the function, up to the next top-level line.
lines = read(service_path).split("\n")
start = next((i for i, line in enumerate(lines) if re.match(r"^static func _make_billing\(", line)), None)
if start is None:
    print(f"check-ad-release: no _make_billing in {service_path}", file=sys.stderr)
    sys.exit(2)
body = []
for line in lines[start + 1:]:
    if line.strip() and not line.startswith((" ", "\t")):
        break
    body.append(line)
code = [line.split("#")[0].rstrip() for line in body if line.split("#")[0].strip()]
play_at = next((i for i, line in enumerate(code) if "return" in line and "PlayBillingBackend" in line), None)
fake_at = next((i for i, line in enumerate(code) if "FakeBilling" in line), None)
if play_at is None:
    problems.append("AdService._make_billing never returns the Play Billing backend (it returns FakeBilling)")
else:
    guarded = play_at > 0 and re.match(r"^\s*if\b.*\b_is_admob_mode\(\)\s*:\s*$", code[play_at - 1])
    if not guarded:
        problems.append("AdService._make_billing returns the Play Billing backend, but not under `if _is_admob_mode():`")
    if fake_at is not None and fake_at < play_at:
        problems.append("AdService._make_billing can return FakeBilling before the Play Billing backend")

# 2. The unit IDs the release workflow wrote.
test_units = set(re.findall(r'const TEST_[A-Z]+: String = "([^"]+)"', read(ids_gd_path)))
if len(test_units) < 3:
    print(f"check-ad-release: found {len(test_units)} TEST_* units in {ids_gd_path}, want 3", file=sys.stderr)
    sys.exit(2)
try:
    with open(cfg_path, encoding="utf-8") as handle:
        cfg_text = handle.read()
except OSError:
    cfg_text = None
    problems.append(f"no {cfg_path}: AdIds would use Google's test units (write-ad-ids.sh did not run)")
if cfg_text is not None:
    section = None
    values = {}
    for raw in cfg_text.split("\n"):
        text = raw.strip()
        if not text or text.startswith(";") or text.startswith("#"):
            continue
        if text.startswith("[") and text.endswith("]"):
            section = text[1:-1].strip()
            continue
        if section == "units" and "=" in text:
            key, _, value = text.partition("=")
            values[key.strip()] = value.strip().strip('"').strip()
    for key in KEYS:
        value = values.get(key, "")
        match = UNIT.match(value)
        if match is None:
            problems.append(f"ad_ids.cfg [units] {key} is missing or malformed: AdIds falls back to its test unit")
        elif value in test_units or match.group(1) == GOOGLE_TEST_PUBLISHER:
            problems.append(f"ad_ids.cfg [units] {key} is one of Google's test units")

if problems:
    for problem in problems:
        print(f"check-ad-release: BLOCKED {problem}", file=sys.stderr)
    print(f"check-ad-release: {len(problems)} reason(s) why this build may not go to the Play release", file=sys.stderr)
    sys.exit(1)
print("check-ad-release: real billing and real ad units, cleared for the Play release")
PY
