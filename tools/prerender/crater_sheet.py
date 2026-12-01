"""The crater sheet's writer (ADR 0059 section 3, plan row P761), MIT.

Usage: python3 -I tools/prerender/crater_sheet.py OUT
Reads OUT/sheet.json (bake_crater.gd's: the sheet's name, its size and each id's rect) and
OUT/post/<id>.png (post.py's 1x frames), writes OUT/strip/<name>: each frame at its rect on a
see-through sheet, as an 8-bit RGBA PNG whose bytes depend only on the pixels (post.py's save
arguments). Refused with exit 7, nothing written: a frame missing or of another size than its
rect, a rect off the sheet or over another, or ink (alpha above 0) on a frame's edge texels,
which would bleed into its neighbour under filtering.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SAVE_ARGS = {"format": "PNG", "optimize": False, "compress_level": 9}  # As post.py's.


def edge_ink(cell):
    """The number of texels with alpha on the border of one cell (an HxWx4 array)."""
    a = cell[..., 3]
    return int((a[0] > 0).sum() + (a[-1] > 0).sum() + (a[1:-1, 0] > 0).sum() + (a[1:-1, -1] > 0).sum())


def main(argv):
    out = Path(argv[1])
    spec = json.loads((out / "sheet.json").read_text())
    width, height = spec["size"]
    sheet = np.zeros((height, width, 4), dtype=np.uint8)
    taken = np.zeros((height, width), dtype=bool)
    refused = []
    for crater_id, (x, y, w, h) in sorted(spec["cells"].items()):
        path = out / "post" / ("%s.png" % crater_id)
        if not path.exists():
            refused.append("crater_sheet: REFUSED %s: no frame %s" % (crater_id, path))
            continue
        with Image.open(path) as image:
            cell = np.asarray(image.convert("RGBA"))
        if cell.shape[:2] != (h, w):
            refused.append("crater_sheet: REFUSED %s: %dx%d, its rect is %dx%d" % (crater_id, cell.shape[1], cell.shape[0], w, h))
        elif x < 0 or y < 0 or x + w > width or y + h > height:
            refused.append("crater_sheet: REFUSED %s: its rect is off the sheet" % crater_id)
        elif taken[y : y + h, x : x + w].any():
            refused.append("crater_sheet: REFUSED %s: its rect overlaps another" % crater_id)
        else:
            ink = edge_ink(cell)
            if ink:
                refused.append("crater_sheet: REFUSED %s: %d texels of ink on its edge" % (crater_id, ink))
            sheet[y : y + h, x : x + w] = cell
            taken[y : y + h, x : x + w] = True
    if refused or not spec["cells"]:
        print("\n".join(refused or ["crater_sheet: no cells in %s" % (out / "sheet.json")]), file=sys.stderr)
        return 7
    (out / "strip").mkdir(exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(out / "strip" / spec["name"], **SAVE_ARGS)
    print("crater_sheet: %d cells in %s" % (len(spec["cells"]), out / "strip" / spec["name"]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
