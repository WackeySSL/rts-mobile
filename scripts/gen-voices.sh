#!/usr/bin/env bash
# Fetch the unit voice lines from ElevenLabs text to speech (ADR 0057 section 7, plan row V2a).
# NEVER run in CI: no workflow calls this script (tests/tools/voicegen/test_voicegen_guards.gd).
# Usage: bash scripts/gen-voices.sh [--dry-run] [--line ID]
#          no argument   every line of tools/voicegen/lines/*.json
#          --line ID     one line
#          --dry-run     print each request (line, voice, format, body); no network call at all
# Key:   this script holds no key. The session's proxy adds it to requests for api.elevenlabs.io
#        from the environment's network secret. The script reads no key variable or file, has no
#        key option, never sets the key header, never prints request or response headers and logs
#        only the line id, the HTTP status and the byte count.
# Guard: before any generation request it reads the plan (GET /v1/user/subscription, only "tier"
#        and "status"). A free tier, a status other than "active" or a failed call stops it: a line
#        made on a free plan never ships (ADR 0057 section 2). Each voice's live category must
#        equal the type its line file names (ADR 0057 section 3).
# Output: tools/voicegen/raw/<faction>/<line>.pcm (the untouched response) and <line>.meta.json
#         (date, plan, request and history ids). Then run scripts/process-voices.sh (row V2a-2).
# Env:   GODOT=<binary> (default: godot).
# Exit:  0 done, 1 a line file is invalid or a request failed, 2 wrong argument or unknown line,
#        3 a tool is missing, 5 the key is missing or refused, 6 the plan guard stopped it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

API="https://api.elevenlabs.io"
RAW="tools/voicegen/raw"
GODOT="${GODOT:-godot}"
DRY_RUN=0
LINE_ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --line)
      [[ $# -ge 2 ]] || { echo "gen-voices: --line needs an id" >&2; exit 2; }
      LINE_ARGS=(--line "$2")
      shift
      ;;
    *) echo "gen-voices: usage: gen-voices.sh [--dry-run] [--line ID]" >&2; exit 2 ;;
  esac
  shift
done
for tool in "$GODOT" curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "gen-voices: MISSING: $tool is not on PATH" >&2; exit 3; }
done

# The project's class cache (autoloads) must exist before a --script run, as in gen-sfx.sh.
bash scripts/seed-extension-list.sh
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

WORK="$(mktemp -d -t gen-voices.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT
code=0
"$GODOT" --headless --path . --script res://tools/voicegen/voicegen.gd -- \
  requests --body-dir "$WORK" "${LINE_ARGS[@]}" >"$WORK/out.txt" 2>&1 || code=$?
grep -E '^voicegen: |SCRIPT ERROR|^ERROR:' "$WORK/out.txt" >&2 || true
[[ "$code" -eq 0 ]] || exit "$code"
grep $'^REQ\t' "$WORK/out.txt" >"$WORK/rows.tsv" || true
echo "gen-voices: $(wc -l <"$WORK/rows.tsv") line(s)"

if [[ "$DRY_RUN" -eq 1 ]]; then
  while IFS=$'\t' read -r _ faction line voice type format body; do
    echo "gen-voices: dry run: $faction/$line voice $voice ($type) format $format"
    cat "$body"
    echo
  done <"$WORK/rows.tsv"
  exit 0
fi

# Status of a GET to $1, the body saved to $2 (000 when curl itself failed).
get() {
  curl -sS -o "$2" -w '%{http_code}' "$API$1" || true
}
refused() {
  echo "gen-voices: $1: HTTP $2: key missing or refused. Add or fix the ElevenLabs network secret for api.elevenlabs.io; stopping." >&2
  exit 5
}

status="$(get /v1/user/subscription "$WORK/plan.json")"
case "$status" in
  200) ;;
  401 | 403) refused subscription "$status" ;;
  *) echo "gen-voices: subscription: HTTP $status: cannot read the plan; stopping, nothing generated." >&2; exit 6 ;;
esac
tier="$(jq -r '.tier // "" | tostring' "$WORK/plan.json" 2>/dev/null || true)"
plan_status="$(jq -r '.status // "" | tostring' "$WORK/plan.json" 2>/dev/null || true)"
rm -f "$WORK/plan.json"
echo "gen-voices: plan: tier '${tier}', status '${plan_status}'"
if [[ -z "$tier" || "${tier,,}" == free* ]]; then
  echo "gen-voices: PLAN GUARD: the tier is free or unknown. A line made on a free plan never ships (ADR 0057 section 2); stopping, nothing generated." >&2
  exit 6
fi
if [[ "$plan_status" != "active" ]]; then
  echo "gen-voices: PLAN GUARD: the plan status is not 'active'; stopping, nothing generated." >&2
  exit 6
fi

declare -A category=()
while IFS=$'\t' read -r _ faction line voice type format body; do
  if [[ -z "${category[$voice]:-}" ]]; then
    status="$(get "/v1/voices/$voice" "$WORK/voice.json")"
    [[ "$status" != 401 && "$status" != 403 ]] || refused "voice $voice" "$status"
    [[ "$status" == 200 ]] || { echo "gen-voices: voice $voice: HTTP $status; stopping." >&2; exit 1; }
    category[$voice]="$(jq -r '.category // "" | tostring' "$WORK/voice.json")"
  fi
  if [[ "${category[$voice]}" != "$type" ]]; then
    echo "gen-voices: voice $voice is '${category[$voice]}', its line file says '$type'; stopping (ADR 0057 section 3)." >&2
    exit 1
  fi
done <"$WORK/rows.tsv"

failed=0
while IFS=$'\t' read -r _ faction line voice type format body; do
  mkdir -p "$RAW/$faction"
  part="$WORK/$faction.$line.part"
  result="$(curl -sS -X POST -o "$part" -H 'Content-Type: application/json' --data-binary "@$body" \
    -w '%{http_code} %{size_download} %header{request-id} %header{history-item-id}' \
    "$API/v1/text-to-speech/$voice?output_format=$format" || true)"
  read -r status bytes request_id history_id <<<"$result"
  echo "gen-voices: $faction/$line HTTP $status $bytes bytes"
  case "$status" in
    200) ;;
    401 | 403) refused "$faction/$line" "$status" ;;
    *) failed=1; continue ;;
  esac
  mv "$part" "$RAW/$faction/$line.pcm"
  jq -n --arg date "$(date -u +%F)" --arg plan "$tier" --arg request_id "${request_id:-}" \
    --arg history_item_id "${history_id:-}" --arg voice_category "$type" --arg format "$format" \
    '{date: $date, plan: $plan, request_id: $request_id, history_item_id: $history_item_id,
      voice_category: $voice_category, output_format: $format}' >"$RAW/$faction/$line.meta.json"
done <"$WORK/rows.tsv"
exit "$failed"
