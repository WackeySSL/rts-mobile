#!/usr/bin/env bash
# The ad release guard: a Play release build must not ship the stand-ins of development: it fails while any of these holds.
#   1. `AdService._make_billing` can return the FakeBilling on the Play path: it must return the Play
#      Billing backend under `_is_admob_mode()` (the `play` feature, Android, the plugins present), and
#      FakeBilling may only follow that return as the fallback of the other builds.
#   2. The ad unit IDs the release workflow wrote (`ad_ids.cfg`, ADR 0039 section 9, ADR 0040 section
#      7) are Google's test units: the file is missing, a key (banner, interstitial, rewarded) is
#      missing or malformed (AdIds then falls back to its test unit), or a unit is one of AdIds'
#      TEST_* constants or sits under Google's test publisher.
#   3. The privacy policy packed in the game (row 285) is missing, still holds a blank ("TO BE ADDED": the
#      contact email, the date) or does not name Google Play Billing, which such a build sells through (1).
# Which build is the Play release: the CALLER says so. Only the release workflow (the one naming
# the `play-release` environment) runs this with `--channel release`,
# after `scripts/release/write-play-config.sh` and before it exports (tests/project/test_ad_release_guard.gd pins it).
# The internal-testing build (`Android internal`, real App ID with Google's test units, ADR 0040
# section 5) and debug builds keep test units and FakeBilling on purpose: `--channel internal` and
# `--channel debug` check nothing and exit 0. No channel given counts as release (fail closed).
# No ID value is printed, only the key and the reason. Out of scope: the AdMob App ID, and whether
# PlayBillingBackend exists.
# Usage: bash scripts/ci/check-ad-release.sh [--channel release|internal|debug] [--ad-ids PATH]
#                                            [--ad-service PATH] [--ad-ids-gd PATH] [--policy PATH]
# Exit:  0 cleared (or the channel is not the release), 1 blocked (each reason is named), 2 usage
#        error or an input that is missing or unreadable
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
command -v python3 >/dev/null 2>&1 || { echo "check-ad-release: python3 is missing" >&2; exit 2; }

channel="release"
ad_ids="ad_ids.cfg"
ad_service="game/ads/AdService.gd"
ad_ids_gd="game/ads/AdIds.gd"
policy="assets/legal/privacy-policy.md"
usage() {
  echo "usage: bash scripts/ci/check-ad-release.sh [--channel release|internal|debug] [--ad-ids PATH] [--ad-service PATH] [--ad-ids-gd PATH] [--policy PATH]" >&2
  exit 2
}
while [ $# -gt 0 ]; do
  case "$1" in
    --channel | --ad-ids | --ad-service | --ad-ids-gd | --policy)
      [ $# -ge 2 ] || { echo "check-ad-release: $1 needs a value" >&2; exit 2; }
      case "$1" in
        --channel) channel="$2" ;;
        --ad-ids) ad_ids="$2" ;;
        --ad-service) ad_service="$2" ;;
        --ad-ids-gd) ad_ids_gd="$2" ;;
        --policy) policy="$2" ;;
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

python3 -I - "$ad_service" "$ad_ids_gd" "$ad_ids" "$policy" <<'PY'
import re
import sys

service_path, ids_gd_path, cfg_path, policy_path = sys.argv[1:5]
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
play_at = next((i for i, line in enumerate(code) if "PlayBillingBackend" in line), None)
fake_at = next((i for i, line in enumerate(code) if "FakeBilling" in line), None)
if play_at is None:
    problems.append("AdService._make_billing never returns the Play Billing backend (it returns FakeBilling)")
else:
    # Exactly `if _is_admob_mode():` and, next, exactly `return PlayBillingBackend.new()`.
    exact_return = re.match(r"^\s*return PlayBillingBackend\.new\(\)\s*$", code[play_at])
    exact_guard = play_at > 0 and re.match(r"^\s*if\s+_is_admob_mode\(\)\s*:\s*$", code[play_at - 1])
    if not (exact_return and exact_guard):
        problems.append("AdService._make_billing does not read exactly `if _is_admob_mode():` then `return PlayBillingBackend.new()`")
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
    problems.append(f"no {cfg_path}: AdIds would use Google's test units (the release build writes it: scripts/release/build-play.sh)")
if cfg_text is not None:
    # Godot's ConfigFile reads `[units]` (case-sensitive) and `key="value"` lines; AdIds reads three
    # keys from it. A line that is not a comment, a section or a quoted pair is refused, as is a
    # repeated key, so the file means to this check what it means to the game.
    section = None
    values = {}
    for number, raw in enumerate(cfg_text.split("\n"), 1):
        text = raw.strip()
        if not text or text.startswith(";"):
            continue
        header = re.match(r"^\[([^\[\]]*)\]\s*(;.*)?$", text)
        pair = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*"([^"]*)"\s*(;.*)?$', text)
        if header:
            section = header.group(1)
        elif pair:
            if section == "units":
                if pair.group(1) in values:
                    problems.append(f"ad_ids.cfg line {number}: duplicate key {pair.group(1)}")
                values[pair.group(1)] = pair.group(2).strip()
        else:
            problems.append(f"ad_ids.cfg line {number} is not a comment, a [section] or a quoted key=\"value\" pair")
    for key in KEYS:
        value = values.get(key, "")
        match = UNIT.match(value)
        if match is None:
            problems.append(f"ad_ids.cfg [units] {key} is missing or malformed: AdIds falls back to its test unit")
        elif value in test_units or match.group(1) == GOOGLE_TEST_PUBLISHER:
            problems.append(f"ad_ids.cfg [units] {key} is one of Google's test units")

try:
    with open(policy_path, encoding="utf-8") as fh:
        policy = fh.read()
except OSError:
    problems.append("the packed privacy policy is missing")
else:
    if "TO BE ADDED" in policy:
        problems.append("the privacy policy still holds a blank to fill in (TO BE ADDED)")
    if "Google Play Billing" not in policy:
        problems.append("the privacy policy does not name Google Play Billing")

if problems:
    for problem in problems:
        print(f"check-ad-release: BLOCKED {problem}", file=sys.stderr)
    print(f"check-ad-release: {len(problems)} reason(s) why this build may not go to the Play release", file=sys.stderr)
    sys.exit(1)
print("check-ad-release: real billing, real ad units and a finished privacy policy, cleared for the Play release")
PY
