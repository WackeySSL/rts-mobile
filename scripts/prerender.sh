#!/usr/bin/env bash
# The pre-render bake tool's entry (ADR 0053 section 5, plan row P656a): checks the pinned bake
# image BEFORE any render, then renders one model to raw frames with Godot 4.7.2 on Forward+ over
# Vulkan (Mesa lavapipe) under xvfb-run, through tools/prerender/bake_model.gd. It installs
# nothing. Godot's Forward+ renderer is used only here; the game stays on Compatibility.
# Usage: bash scripts/prerender.sh --preflight
#        bash scripts/prerender.sh --pins    print the pins as "name|version" lines and stop
#        bash scripts/prerender.sh --model RES --sheet RES [--out DIR] [--dirs all|6,7] [--scale 8]
#                                  [--team #HEX] [--composite] [--no-ssao] [--exposure G]
#                                  [--publish RES_DIR]
#        bash scripts/prerender.sh --kit [--model RES] [--out DIR] [--exposure G] [--publish RES_DIR]
#        bash scripts/prerender.sh --fx [--model RES] [--out DIR] [--scale N] [--exposure G]
#                                  [--publish RES_DIR]
#        bash scripts/prerender.sh --crater [--out DIR] [--scale N] [--exposure G] [--publish RES_DIR]
#        bash scripts/prerender.sh --card --sheet RES [--out DIR] [--publish RES_DIR]
#        bash scripts/prerender.sh --check
#   --card        the item card of a pre-rendered building (tools/prerender/bake_card.gd, plan row
#                 P644d): the SVG card's plate with the building's published shadow, hull and anim
#                 frame 0 on it, the key in the faction colour; CPU only, headless. Writes
#                 OUT/post/item_<id>.png; its sources are the sheet and those frames. --sheet is
#                 required (exit 2 without it); --model and the bake flags do not apply.
#   --kit         the terrain kit (ADR 0053 section 7, tools/prerender/bake_kit.gd): bakes every
#                 assets/art/models/terrain/*_detail.tres (or the one --model) into OUT/<id>/,
#                 one PNG per piece, then posts and publishes as below; the sources of a piece
#                 are its model file only, so --sheet is refused (exit 2). The other flags of a
#                 bake do not apply.
#   --fx          the effect flipbooks (ADR 0059 section 3, tools/prerender/bake_fx.gd): bakes
#                 every assets/art/models/fx/*_fx.tres (or the one --model) into OUT/<id>/, one
#                 raw frame per age, posts them, and tools/prerender/fx_strip.py lays the posted
#                 frames side by side in OUT/<id>/strip/<id>.png (refused, exit 7, when a frame
#                 has ink on its cell edge); --publish copies and lists the strip. The source of a
#                 strip is its model file only, so --sheet is refused (exit 2).
#   --crater      the crater sheet (plan row P761, tools/prerender/bake_crater.gd): bakes every
#                 assets/art/models/fx/craters/*.tres together into OUT/craters (its own dir,
#                 so a frame another bake left in OUT is never laid), one raw frame per model, posts
#                 them, and tools/prerender/crater_sheet.py lays them at the rects of
#                 game/view/CraterRegions.gd in OUT/craters/strip/craters.png (refused, exit 7, when a
#                 frame has ink on its edge or does not fit its rect); --publish copies and lists
#                 the sheet with every model as its source. --sheet and --model are refused (exit 2).
#   --preflight   check the image and stop (exit 0 when it is the pinned one)
#   otherwise     check the image, then bake; --out defaults to ${TMPDIR:-/tmp}/prerender. The
#                 flags after the first one are bake_model.gd's (see its header), except
#                 --exposure G (the post's one linear gain, default 1.0) and --publish RES_DIR.
#                 The raw frames stay in OUT, the post (tools/prerender/post.py: box filter to 1x,
#                 PNG with no extra chunks, the clipped-sentinel refusal) writes OUT/post/. With
#                 --publish the posted PNGs are copied to RES_DIR and listed in
#                 assets/art/prerender/manifest.tres with their source model files.
#   --check       check the image; if the machine's stamp (renderer line + Mesa) is the manifest's,
#                 re-render every listed PNG and compare bytes (exit 1 on a difference); any other
#                 stamp is exit 5 and nothing is rendered.
# The pins (ADR 0053 section 5): Ubuntu 24.04.5 LTS; mesa-vulkan-drivers, libgl1-mesa-dri,
#   libglx-mesa0, libgbm1 and mesa-libgallium 25.2.8-0ubuntu0.24.04.5; libllvm20
#   1:20.1.2-0ubuntu1~24.04.3; xvfb 2:21.1.12-1ubuntu1.9; Python 3.13 with the numpy and Pillow
#   pins of tools/prerender/requirements.txt (2.5.3 and 12.3.0); Godot 4.7.2.
# Env:   GODOT=<binary> (default: godot).
#        PRERENDER_VERSIONS_FILE=FILE  read what is installed from FILE (one "name version" per
#                 line: os, godot, python, numpy, pillow and the package names) instead of from
#                 the machine; for the tests of this script's exit codes.
#        PRERENDER_TOOLS="a b"  the commands that must exist (default: the Godot binary,
#                 xvfb-run, dpkg-query, python3).
#        PRERENDER_STAMP=TEXT, PRERENDER_MANIFEST=FILE  --check takes this machine's stamp and the
#                 manifest from here (the tests); the stamp is otherwise asked of Godot.
#        PRERENDER_SKIP_IMPORT=1  skip the import step when the caller just ran it.
#        PRERENDER_TERRAIN_DIR=DIR  --kit without --model bakes DIR/*_detail.tres instead of
#                 assets/art/models/terrain/ (the tests).
#        PRERENDER_FX_DIR=DIR  --fx without --model bakes DIR/*_fx.tres instead of
#                 assets/art/models/fx/ (the tests).
#        PRERENDER_CRATER_DIR=DIR  --crater bakes DIR/*.tres instead of
#                 assets/art/models/fx/craters/ (the tests).
# Exit:  0 ok
#        1 the bake failed: Godot exited with an error or wrote SCRIPT ERROR, ERROR: or Parse
#          Error, or no frame was written
#        2 bad usage (no flags, a flag without its value, an --out that resolves to / or to the
#          project dir or a dir above it, --kit or --fx with --sheet, or --kit or --fx with no
#          model to bake, more than one of --kit, --fx, --card and --crater; the message says
#          which)
#        3 a tool is missing; the message names it and what to install
#        4 the image differs from the pin; one line per package: expected, found
#        5 --check: the machine's renderer stamp is not the manifest's; nothing is compared
#        6 the post refused the frames (a clipped sentinel pixel: frame and count are named)
#        7 --fx: the strip writer refused the frames (ink on a cell edge, or frames that differ);
#          --crater: the sheet writer refused them (ink on an edge, a frame that misfits its rect)
# Bash 3.2 compatible.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

GODOT="${GODOT:-godot}"
ENTRY="res://tools/prerender/bake_model.gd"
PATTERN='SCRIPT ERROR|^ERROR:|Parse Error'
PYPINS="tools/prerender/requirements.txt"
PINS="os|Ubuntu 24.04.5 LTS
godot|4.7.2
python|3.13
numpy|$(sed -n 's/^numpy==//p' "$PYPINS")
pillow|$(sed -n 's/^Pillow==//p' "$PYPINS")
mesa-vulkan-drivers|25.2.8-0ubuntu0.24.04.5
libgl1-mesa-dri|25.2.8-0ubuntu0.24.04.5
libglx-mesa0|25.2.8-0ubuntu0.24.04.5
libgbm1|25.2.8-0ubuntu0.24.04.5
mesa-libgallium|25.2.8-0ubuntu0.24.04.5
libllvm20|1:20.1.2-0ubuntu1~24.04.3
xvfb|2:21.1.12-1ubuntu1.9"

if [ "$#" -eq 0 ]; then
  sed -n '2,/^# Bash 3.2/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
if [ "$1" = "--pins" ]; then  # The one copy of the pins: scripts/cloud/install-prerender.sh reads it.
  echo "$PINS"
  exit 0
fi

# Tools first: a missing one is its own exit code, before any version is read.
for tool in ${PRERENDER_TOOLS:-"$GODOT" xvfb-run dpkg-query python3}; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "prerender: TOOL MISSING: '$tool' is not on PATH (GODOT=/path/to/godot for Godot; xvfb, dpkg and python3 come with the pinned image, see docs/adr/0053)." >&2
    exit 3
  fi
done

# What is installed for one pin name: from the fixture file or from the machine.
found_version() {
  local name="$1" got=""
  if [ -n "${PRERENDER_VERSIONS_FILE:-}" ]; then
    got="$(awk -v k="$name" '$1 == k { sub(/^[^ ]+ +/, ""); print; exit }' "$PRERENDER_VERSIONS_FILE")"
    echo "${got:-(not found)}"
    return
  fi
  case "$name" in
    os) got="$(sed -n 's/^PRETTY_NAME="\(.*\)"$/\1/p' /etc/os-release)" ;;
    godot) got="$("$GODOT" --version 2>/dev/null | head -n 1)" ;;
    python) got="$(python3 -I -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>/dev/null)" ;;
    numpy) got="$(python3 -I -c 'import numpy; print(numpy.__version__)' 2>/dev/null)" ;;
    pillow) got="$(python3 -I -c 'import PIL; print(PIL.__version__)' 2>/dev/null)" ;;
    *) got="$(dpkg-query -W -f='${Version}' "$name" 2>/dev/null)" ;;
  esac
  echo "${got:-(not installed)}"
}

mismatches=0
while IFS='|' read -r name want; do
  have="$(found_version "$name")"
  ok=0
  if [ "$name" = godot ]; then
    case "$have" in "$want".*) ok=1 ;; esac
  elif [ "$have" = "$want" ]; then
    ok=1
  fi
  if [ "$ok" -eq 0 ]; then
    echo "prerender: MISMATCH $name: expected $want, found $have" >&2
    mismatches=$((mismatches + 1))
  fi
done <<<"$PINS"
if [ "$mismatches" -gt 0 ]; then
  echo "prerender: the image is not the pinned one ($mismatches differ). Nothing was rendered and nothing was installed (ADR 0053 section 5)." >&2
  exit 4
fi
echo "prerender: preflight OK (the pinned image)"
if [ "$1" = "--preflight" ]; then
  exit 0
fi

MANIFEST="${PRERENDER_MANIFEST:-assets/art/prerender/manifest.tres}"
# Runs a tool script of the bake under xvfb on Forward+ over Vulkan; the log goes to stdout.
run_godot() {
  xvfb-run -a "$GODOT" --path . --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy \
    --script "$@"
}
mesa="$(found_version mesa-vulkan-drivers)"
if [ "${PRERENDER_SKIP_IMPORT:-0}" != 1 ]; then
  "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fi

if [ "$1" = "--check" ]; then
  listing=""
  [ -n "${PRERENDER_STAMP:-}" ] || listing="$(run_godot res://tools/prerender/write_manifest.gd -- --mesa "$mesa" --stamp-only 2>&1 || true)"
  have="${PRERENDER_STAMP:-$(sed -n 's/^prerender-stamp: //p' <<<"$listing")}"
  want="$(sed -n 's/^stamp = "\(.*\)"$/\1/p' "$MANIFEST")"
  if [ "$have" != "$want" ]; then
    echo "prerender: STAMP differs: manifest '$want', this machine '$have'. Nothing was compared; a new image is a re-bake row (ADR 0053 section 5)." >&2
    exit 5
  fi
  differ=0
  tmp="$(mktemp -d -t prerender-check.XXXXXX)"
  while IFS='|' read -r png _ _ _ sources exposure; do
    model="$(tr ';' '\n' <<<"$sources" | sed -n 's/=.*//; /_detail\.tres$/p; /_fx\.tres$/p')"
    crater="$(tr ';' '\n' <<<"$sources" | sed -n 's/=.*//; \|/models/fx/craters/|p' | head -n 1)"
    sheet="$(tr ';' '\n' <<<"$sources" | sed -n 's/=.*//; /_sheet\.tres$/p')"
    if [ -n "$crater" ]; then
      here="$tmp/craters-$exposure"
      if [ ! -d "$here/post" ]; then
        PRERENDER_SKIP_IMPORT=1 bash "${BASH_SOURCE[0]}" --crater --out "$here" --exposure "$exposure" >/dev/null || exit $?
        mv "$here/craters/strip" "$here/post"
      fi
    elif [ -z "$model" ] && [ -n "$sheet" ] && [ "${png#*/icons/item_}" != "$png" ]; then
      here="$tmp/card-$(basename "$png" .png)"
      PRERENDER_SKIP_IMPORT=1 bash "${BASH_SOURCE[0]}" --card --sheet "$sheet" --out "$here" >/dev/null || exit $?
    elif [ -z "$model" ]; then
      echo "prerender: DIFFERS $png (no _detail.tres or _fx.tres source listed)" >&2
      differ=$((differ + 1))
      continue
    else
      # One bake per (model, sheet, exposure): kit pieces of one model share it, while unit
      # entries re-published at another exposure or from another sheet get their own.
      here="$tmp/$(printf '%s|%s|%s' "$model" "$sheet" "$exposure" | sha256sum | cut -c1-16)"
      if [ ! -d "$here/post" ] && [ "${model%_fx.tres}" != "$model" ]; then
        PRERENDER_SKIP_IMPORT=1 bash "${BASH_SOURCE[0]}" --fx --model "$model" --out "$here" --exposure "$exposure" >/dev/null || exit $?
        mv "$here/$(basename "$model" _fx.tres)/strip" "$here/post"
      elif [ ! -d "$here/post" ] && [ -z "$sheet" ]; then
        PRERENDER_SKIP_IMPORT=1 bash "${BASH_SOURCE[0]}" --kit --model "$model" --out "$here" --exposure "$exposure" >/dev/null || exit $?
        mv "$here/$(basename "$model" _detail.tres)/post" "$here/post"
      elif [ ! -d "$here/post" ]; then
        PRERENDER_SKIP_IMPORT=1 bash "${BASH_SOURCE[0]}" --model "$model" --sheet "$sheet" --out "$here" --exposure "$exposure" >/dev/null || exit $?
      fi
    fi
    if ! cmp -s "$here/post/$(basename "$png")" "${png#res://}"; then
      echo "prerender: DIFFERS $png" >&2
      differ=$((differ + 1))
    fi
  done < <(sed -n 's/^prerender-entry: //p' <<<"$listing")
  rm -rf "$tmp"
  [ "$differ" -eq 0 ] || exit 1
  echo "prerender: check OK (same stamp, every listed PNG byte-identical)"
  exit 0
fi

kit=0
fx=0
card=0
crater=0
modes=""
while [ $# -gt 0 ]; do
  case "$1" in
    --kit) kit=1 ;;
    --fx) fx=1 ;;
    --card) card=1 ;;
    --crater) crater=1 ;;
    *) break ;;
  esac
  modes="$modes $1"
  shift
done
if [ "$(wc -w <<<"$modes")" -gt 1 ]; then
  echo "prerender: one mode at a time, not${modes}. Nothing was rendered." >&2
  exit 2
fi
args=()
exposure=1.0
publish=""
# A flag that takes a value must have one: an empty value or the next flag is a usage error, so
# `--out` with nothing after it can never turn into `/<id>` at the filesystem root.
need_value() {
  case "${2:-}" in
    "" | --*)
      echo "prerender: $1 needs a value (got '${2:-}'). Nothing was rendered." >&2
      exit 2
      ;;
  esac
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    --exposure) need_value "$1" "${2:-}"; exposure="$2"; shift 2 ;;
    --publish) need_value "$1" "${2:-}"; publish="$2"; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
has_out=0
out="${TMPDIR:-/tmp}/prerender"
model=""
sheet=""
for i in "${!args[@]}"; do
  case "${args[$i]}" in
    --out | --model | --sheet) need_value "${args[$i]}" "${args[$((i + 1))]:-}" ;;
  esac
  if [ "${args[$i]}" = "--out" ]; then has_out=1; out="${args[$((i + 1))]}"; fi
  if [ "${args[$i]}" = "--model" ]; then model="${args[$((i + 1))]}"; fi
  if [ "${args[$i]}" = "--sheet" ]; then sheet="${args[$((i + 1))]}"; fi
done
# A kit piece's only source is its model file (ADR 0053 section 7): a sheet is refused, not
# listed as a source.
if [ "$kit" -eq 1 ] && [ -n "$sheet" ]; then
  echo "prerender: --sheet does not apply to --kit (a kit piece has no sheet; its only source is its model file). Nothing was rendered." >&2
  exit 2
fi
if [ "$crater" -eq 1 ] && { [ -n "$sheet" ] || [ -n "$model" ]; }; then
  echo "prerender: --sheet and --model do not apply to --crater (the sheet is every model in the crater dir). Nothing was rendered." >&2
  exit 2
fi
if [ "$fx" -eq 1 ] && [ -n "$sheet" ]; then
  echo "prerender: --sheet does not apply to --fx (a flipbook has no sheet; its only source is its model file). Nothing was rendered." >&2
  exit 2
fi
if [ "$has_out" -eq 0 ]; then args+=(--out "$out"); fi
# OUT gets OUT/post removed and rewritten: refuse the filesystem root, the project dir and any
# dir above it, resolved first so `.`, `..` and `/tmp/..` count too.
project="$(pwd -P)"
resolved="$(realpath -m -- "$out")"
case "$project/" in
  "${resolved%/}/"*)
    echo "prerender: --out '$out' resolves to '$resolved', the filesystem root, the project dir or a dir above it; give a dir of its own. Nothing was rendered." >&2
    exit 2
    ;;
esac

# Bakes the one model ARGS says, posts it and, with --publish, copies and lists it.
bake_one() {
  local entry="$1" log status=0
  log="$(mktemp -t prerender.XXXXXX)"
  run_godot "$entry" -- "${args[@]}" >"$log" 2>&1 || status=$?
  cat "$log"
  if [ "$status" -ne 0 ] || grep -Eq "$PATTERN" "$log" || ! grep -Eq '^bake_(model|fx|crater): .*frames in' "$log"; then
    echo "prerender: FAILED (Godot exit $status)" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
  rm -rf "$out/post"
  local ground=""
  if [ "$kit" -eq 1 ]; then ground="--ground"; fi  # The kit's ground pieces (post.py, P656c2s).
  python3 -I tools/prerender/post.py "$out" --exposure "$exposure" $ground || exit 6
  local made="$out/post"
  if [ "$fx" -eq 1 ]; then
    rm -rf "$out/strip"
    python3 -I tools/prerender/fx_strip.py "$out" || exit 7
    made="$out/strip"
  fi
  if [ "$crater" -eq 1 ]; then
    rm -rf "$out/strip"
    python3 -I tools/prerender/crater_sheet.py "$out" || exit 7
    made="$out/strip"
  fi
  if [ -n "$publish" ]; then
    mkdir -p "${publish#res://}"
    cp "$made"/*.png "${publish#res://}/"
    local pngs="" f sources artmodel
    for f in "$made"/*.png; do
      pngs="$pngs,${publish%/}/$(basename "$f")"
      # A building frame is read as bytes at match start (ADR 0053 section 5): "Keep File", as
      # artgen writes for an SVG frame. Kit tiles keep Godot's lossless texture import.
      if [ -n "$sheet" ]; then
        printf '[remap]\n\nimporter="keep"\n' >"${publish#res://}/$(basename "$f").import"
      fi
    done
    sources="$model"
    if [ -n "$sheet" ]; then sources="$sources,$sheet"; fi
    artmodel="$(echo "$model" | sed 's/_detail\.tres$/.tres/')"
    if [ "$artmodel" != "$model" ] && [ -f "${artmodel#res://}" ]; then sources="$sources,$artmodel"; fi
    run_godot res://tools/prerender/write_manifest.gd -- --mesa "$mesa" --png "${pngs#,}" \
      --sources "$sources" --exposure "$exposure"
  fi
}

if [ "$crater" -eq 1 ]; then
  craterdir="${PRERENDER_CRATER_DIR:-assets/art/models/fx/craters}"
  prefix="res://"
  case "$craterdir" in /*) prefix="" ;; esac
  model=""
  for f in "$craterdir"/*.tres; do
    if [ -f "$f" ]; then model="$model,$prefix$f"; fi
  done
  model="${model#,}"
  if [ -z "$model" ]; then
    echo "prerender: no crater model (*.tres) in '$craterdir'. Nothing was rendered." >&2
    exit 2
  fi
  passed=("${args[@]}")
  out="$out/craters"  # Its own dir: a frame left by another bake in OUT is never laid.
  args=(--models "$model" --out "$out")
  for i in "${!passed[@]}"; do
    if [ "${passed[$i]}" = "--scale" ]; then args+=(--scale "${passed[$((i + 1))]}"); fi
  done
  bake_one res://tools/prerender/bake_crater.gd
  exit 0
fi

if [ "$fx" -eq 1 ]; then
  base_out="$out"
  models="$model"
  if [ -z "$models" ]; then
    fxdir="${PRERENDER_FX_DIR:-assets/art/models/fx}"
    prefix="res://"
    case "$fxdir" in /*) prefix="" ;; esac
    for f in "$fxdir"/*_fx.tres; do
      if [ -f "$f" ]; then models="$models $prefix$f"; fi
    done
    if [ -z "$models" ]; then
      echo "prerender: no effect model (*_fx.tres) in '$fxdir'. Nothing was rendered." >&2
      exit 2
    fi
  fi
  passed=("${args[@]}")
  for model in $models; do
    id="$(basename "$model" _fx.tres)"
    out="$base_out/$id"
    args=(--model "$model" --out "$out")
    for i in "${!passed[@]}"; do
      if [ "${passed[$i]}" = "--scale" ]; then args+=(--scale "${passed[$((i + 1))]}"); fi
    done
    bake_one res://tools/prerender/bake_fx.gd
  done
  exit 0
fi

if [ "$card" -eq 1 ]; then
  if [ -z "$sheet" ]; then
    echo "prerender: --card needs --sheet (the building's pre-rendered sheet). Nothing was written." >&2
    exit 2
  fi
  rm -rf "$out/post"
  mkdir -p "$out/post"
  log="$(mktemp -t prerender.XXXXXX)"
  status=0
  "$GODOT" --headless --path . --script res://tools/prerender/bake_card.gd -- --sheet "$sheet" \
    --out "$out/post" >"$log" 2>&1 || status=$?
  cat "$log"
  if [ "$status" -ne 0 ] || grep -Eq "$PATTERN" "$log" || ! grep -q '^bake_card: wrote' "$log"; then
    echo "prerender: FAILED (Godot exit $status)" >&2
    rm -f "$log"
    exit 1
  fi
  sources="$sheet$(sed -n 's/^bake_card-source: /,/p' "$log" | tr -d '\n')"
  rm -f "$log"
  if [ -n "$publish" ]; then
    mkdir -p "${publish#res://}"
    cp "$out"/post/*.png "${publish#res://}/"
    pngs=""
    for f in "$out"/post/*.png; do pngs="$pngs,${publish%/}/$(basename "$f")"; done
    run_godot res://tools/prerender/write_manifest.gd -- --mesa "$mesa" --png "${pngs#,}" \
      --sources "$sources" --exposure 1.0
  fi
  exit 0
fi
if [ "$kit" -eq 1 ]; then
  base_out="$out"
  models="$model"
  if [ -z "$models" ]; then
    terrain="${PRERENDER_TERRAIN_DIR:-assets/art/models/terrain}"
    prefix="res://"
    case "$terrain" in /*) prefix="" ;; esac
    for f in "$terrain"/*_detail.tres; do
      if [ -f "$f" ]; then models="$models $prefix$f"; fi
    done
    if [ -z "$models" ]; then
      echo "prerender: no terrain model (*_detail.tres) in '$terrain'. Nothing was rendered." >&2
      exit 2
    fi
  fi
  for model in $models; do
    id="$(basename "$model" _detail.tres)"
    out="$base_out/$id"
    args=(--model "$model" --out "$out")
    bake_one res://tools/prerender/bake_kit.gd
  done
  exit 0
fi
bake_one "$ENTRY"
