#!/usr/bin/env python3
"""Builds the unit-marker comparison sheets from the shots of scenes/dev/unit_marker_shots.tscn.

    python3 docs/proof/unit-marker/make_sheets.py <shots dir> <out dir>

One sheet per option (A frame, B arcs, C ticks): each row is one case (faction, ground, zoom),
today's ring on the left, the option on the right, both cropped round the units at the 2x
(deviceScaleFactor 2) size. The last row is the portrait shot. A fourth sheet shows all four
side by side on grass at zoom 1. Developer tool, not part of the game.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OPTIONS = {"frame": "A - building frame", "arcs": "B - segmented ground ring", "ticks": "C - ground diamond ticks"}
FACTIONS = ["ironward", "facet"]
GROUNDS = ["grass", "sand", "dark"]
ZOOMS = ["1.0", "0.75"]
# The crop round the units in a 2560x1440 shot (the camera centres the band 12 px above the
# band centre), and in a 1440x2560 portrait one.
CROP = (840, 444, 1800, 1044)
CROP_PORTRAIT = (240, 1084, 1200, 1684)
LABEL_H = 44
GAP = 8
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(size):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def tile(path, crop, caption):
    image = Image.open(path).convert("RGB").crop(crop)
    out = Image.new("RGB", (image.width, image.height + LABEL_H), (28, 33, 39))
    out.paste(image, (0, LABEL_H))
    ImageDraw.Draw(out).text((12, 8), caption, fill=(255, 255, 255), font=font(24))
    return out


def grid(rows, title):
    width = max(sum(t.width for t in row) + GAP * (len(row) - 1) for row in rows)
    height = sum(row[0].height for row in rows) + GAP * (len(rows) - 1) + 70
    sheet = Image.new("RGB", (width, height), (14, 17, 21))
    ImageDraw.Draw(sheet).text((12, 16), title, fill=(255, 255, 255), font=font(34))
    y = 70
    for row in rows:
        x = 0
        for t in row:
            sheet.paste(t, (x, y))
            x += t.width + GAP
        y += row[0].height + GAP
    return sheet


def save(sheet, path):
    """256 colours keep a sheet near 1 MB; the markers are flat white and dark, so they stay exact."""
    sheet.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(path, optimize=True)


def main():
    shots, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for option, name in OPTIONS.items():
        rows = []
        for faction in FACTIONS:
            for ground in GROUNDS:
                for zoom in ZOOMS:
                    case = f"{faction} - {ground} - zoom {zoom}"
                    rows.append([
                        tile(shots / f"ring-{faction}-{ground}-z{zoom}.png", CROP, f"Before: ring | {case}"),
                        tile(shots / f"{option}-{faction}-{ground}-z{zoom}.png", CROP, f"{name} | {case}"),
                    ])
        case = "ironward - grass - zoom 1.0 - portrait"
        rows.append([
            tile(shots / f"ring-ironward-grass-z1.0-portrait.png", CROP_PORTRAIT, f"Before: ring | {case}"),
            tile(shots / f"{option}-ironward-grass-z1.0-portrait.png", CROP_PORTRAIT, f"{name} | {case}"),
        ])
        sheet = grid(rows, f"Unit selection marker: before vs {name}")
        save(sheet, out / f"sheet-{option}.png")
    rows = []
    for faction in FACTIONS:
        rows.append([
            tile(shots / f"{o}-{faction}-grass-z1.0.png", CROP, f"{label} | {faction}")
            for o, label in [("ring", "Before: ring")] + list(OPTIONS.items())
        ])
    save(grid(rows, "All options side by side - grass - zoom 1.0"), out / "sheet-overview.png")


if __name__ == "__main__":
    main()
