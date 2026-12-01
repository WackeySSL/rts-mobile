"""The effect flipbooks' strip writer (ADR 0059 section 3, plan row P760), MIT.

Usage: python3 -I tools/prerender/fx_strip.py OUT
Reads OUT/post/<id>_fNN.png (post.py's 1x frames of one model), writes OUT/strip/<id>.png: the
frames side by side in order, one square cell each, as an 8-bit RGBA PNG whose bytes depend only
on the pixels (post.py's save arguments). Refused with exit 7, nothing written: frames that are
not square or not one size, a gap in the numbering, or ink (alpha above 0) on a cell's edge, which
would bleed into its neighbour and clip the puff (ADR 0059's scene-4 flaw).
"""
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SAVE_ARGS = {"format": "PNG", "optimize": False, "compress_level": 9}  # As post.py's.
FRAME = re.compile(r"^(?P<id>.+)_f(?P<n>\d\d)\.png$")


def edge_ink(cell):
    """The number of texels with alpha on the border of one cell (an HxWx4 array)."""
    a = cell[..., 3]
    return int((a[0] > 0).sum() + (a[-1] > 0).sum() + (a[1:-1, 0] > 0).sum() + (a[1:-1, -1] > 0).sum())


def main(argv):
    out = Path(argv[1])
    frames = {}
    for path in sorted((out / "post").glob("*_f[0-9][0-9].png")):
        match = FRAME.match(path.name)
        with Image.open(path) as image:
            frames.setdefault(match["id"], []).append((int(match["n"]), np.asarray(image.convert("RGBA"))))
    refused = []
    strips = {}
    for fx_id, listed in sorted(frames.items()):
        listed.sort(key=lambda pair: pair[0])
        sizes = {cell.shape[:2] for _, cell in listed}
        if [n for n, _ in listed] != list(range(len(listed))):
            refused.append("fx_strip: REFUSED %s: the frames are not numbered 00 to %02d" % (fx_id, len(listed) - 1))
        elif len(sizes) != 1 or next(iter(sizes))[0] != next(iter(sizes))[1]:
            refused.append("fx_strip: REFUSED %s: the frames are not square and of one size" % fx_id)
        else:
            for n, cell in listed:
                ink = edge_ink(cell)
                if ink:
                    refused.append("fx_strip: REFUSED %s frame %02d: %d texels of ink on the cell edge" % (fx_id, n, ink))
            strips[fx_id] = np.concatenate([cell for _, cell in listed], axis=1)
    if refused or not strips:
        print("\n".join(refused or ["fx_strip: no frames in %s" % (out / "post")]), file=sys.stderr)
        return 7
    (out / "strip").mkdir(exist_ok=True)
    for fx_id, strip in strips.items():
        Image.fromarray(strip, "RGBA").save(out / "strip" / ("%s.png" % fx_id), **SAVE_ARGS)
        print("fx_strip: %s, %d frames in %s" % (fx_id, strip.shape[1] // strip.shape[0], out / "strip"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
