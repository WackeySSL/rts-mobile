"""Writes the team-recolour fixtures of ADR 0053 section 4 (plan row P644a).

Each fixture is a small lit render of a hull-and-dome model, drawn twice from the same lights at 8 texels
per output texel and box-filtered to 1x in linear light, the way the bake's post does (ADR 0053 section 3):

  src_<crop>.png          the team material at the sentinel albedo (#D234D2), the keyed frame
  truth_<name>_<crop>.png the same render with the team material at that player's albedo, the ground truth

The lights are coloured (a warm key, a cool fill, a sky ambient), the surface has weathering and edge
occlusion, and the dome has a white specular lobe, so the formula is tested where it is only an
approximation: light that is not neutral, antialiased edges against steel and dark trim, and a white
highlight. Nothing here ships. Run: python3 -I tools/prerender/make_recolour_fixtures.py <out dir>
Needs numpy and Pillow (tools/prerender/requirements.txt).
"""

import sys

import numpy as np
from PIL import Image

SENTINEL_MID = "#D234D2"
TARGETS = {"signal": "#E8681F", "kobolt": "#3F6FE0"}  # WorldSort.TRIADS mids of the two default players
W, H, SS = 120, 100, 8
STEEL = np.array([0.30, 0.31, 0.33])
DARK = np.array([0.045, 0.045, 0.05])
RUST = np.array([0.42, 0.17, 0.06])  # a warm, non-key paint that the key must not take
KEY = np.array([1.00, 0.93, 0.82])  # mildly warm: a 1 : 0.88 : 0.70 sun with a bluer fill gave a mean error of 3.85 on the hull, Signal
FILL = np.array([0.55, 0.65, 0.85]) * 0.5
SKY = np.array([0.22, 0.25, 0.30])
LIGHT_DIR = np.array([0.45, 0.55, 0.70]) / np.linalg.norm([0.45, 0.55, 0.70])
FILL_DIR = np.array([-0.80, 0.50, 0.30]) / np.linalg.norm([-0.80, 0.50, 0.30])


def to_lin(c):
    c = np.asarray(c, dtype=np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def hex_lin(h):
    return to_lin(np.array([int(h[i : i + 2], 16) for i in (1, 3, 5)]) / 255.0)


def inside(poly, u, v):
    """Even-odd test of the convex polygon `poly` (list of (x, y)) over the grids u, v."""
    out = np.ones(u.shape, bool)
    n = len(poly)
    for i in range(n):
        x0, y0 = poly[i]
        x1, y1 = poly[(i + 1) % n]
        out &= ((x1 - x0) * (v - y0) - (y1 - y0) * (u - x0)) >= 0
    return out


def scene(crop):
    """Per sample: coverage, material (0 steel, 1 team, 2 dark, 3 rust), normal, specular, occlusion."""
    ys, xs = np.mgrid[0 : H * SS, 0 : W * SS]
    u = (xs + 0.5) / SS
    v = (ys + 0.5) / SS
    cov = np.zeros(u.shape, bool)
    mat = np.zeros(u.shape, np.int8)
    nrm = np.zeros(u.shape + (3,))
    spec = np.zeros(u.shape)
    occ = np.ones(u.shape)
    ox, oy = 60.0, 30.0
    top = [(ox, oy - 20), (ox + 40, oy), (ox, oy + 20), (ox - 40, oy)]
    left = [(ox - 40, oy), (ox, oy + 20), (ox, oy + 46), (ox - 40, oy + 26)]
    right = [(ox, oy + 20), (ox + 40, oy), (ox + 40, oy + 26), (ox, oy + 46)]
    for poly, n in ((top, (0, 0, 1)), (left, (-0.707, 0.707, 0)), (right, (0.707, 0.707, 0))):
        m = inside(poly, u, v)
        cov |= m
        nrm[m] = n
    # Edge occlusion: the vertical corner and the foot of each side darken a little.
    occ *= 1.0 - 0.35 * np.exp(-np.abs(u - ox) / 5.0) * (v > oy + 20)
    occ *= 1.0 - 0.30 * np.clip((v - (oy + 38)) / 8.0, 0, 1) * (v > oy + 20)
    if crop == "hull":
        plates = [
            ([(ox, oy - 11), (ox + 22, oy), (ox, oy + 11), (ox - 22, oy)], 1),  # team plate on the roof
            ([(ox + 6, oy + 27), (ox + 34, oy + 13), (ox + 34, oy + 21), (ox + 6, oy + 35)], 1),  # stripe
            ([(ox - 34, oy + 12), (ox - 8, oy + 25), (ox - 8, oy + 33), (ox - 34, oy + 20)], 1),
            ([(ox - 5, oy - 3), (ox + 5, oy - 3), (ox + 5, oy + 3), (ox - 5, oy + 3)], 3),  # rust hatch
        ]
        for poly, mid in plates:
            mat[inside(poly, u, v) & cov] = mid
        # Dark trim: a 1.5 px rim along the top diamond's edges.
        rim = cov & ~inside(shrink(top, 1.5), u, v) & inside(top, u, v)
        mat[rim] = 2
    else:  # a dome turret on a steel ring, over the box's roof
        cx, cy, r = ox, oy - 4, 17.0
        ring = ((u - cx) / (r + 5)) ** 2 + ((v - cy - 5) / ((r + 5) * 0.5)) ** 2 <= 1.0
        cov |= ring
        mat[ring] = 0
        nrm[ring] = (0, 0, 1)
        dx, dy = (u - cx) / r, (v - cy) / r
        d2 = dx * dx + dy * dy
        dome = d2 <= 1.0
        cov |= dome
        mat[dome] = 1
        z = np.sqrt(np.clip(1 - d2, 0, 1))
        nrm[dome] = np.stack([dx[dome], dy[dome] + 0.2, z[dome]], axis=-1)
        nn = np.linalg.norm(nrm[dome], axis=-1, keepdims=True)
        nrm[dome] = nrm[dome] / nn
        half = (LIGHT_DIR + np.array([0, 0, 1.0])) / np.linalg.norm(LIGHT_DIR + np.array([0, 0, 1.0]))
        spec[dome] = 0.28 * np.clip((nrm[dome] * half).sum(-1), 0, 1) ** 48
        band = dome & (np.abs(dy) < 0.12)  # a dark gun slit across the dome
        mat[band] = 2
        occ[dome] *= 1.0 - 0.45 * d2[dome] ** 3
    return cov, mat, nrm, spec, occ, u, v


def shrink(poly, d):
    cx = sum(p[0] for p in poly) / len(poly)
    cy = sum(p[1] for p in poly) / len(poly)
    out = []
    for x, y in poly:
        k = np.hypot(x - cx, y - cy)
        out.append((x - (x - cx) / k * d, y - (y - cy) / k * d))
    return out


def shade(parts, team_albedo, gain):
    cov, mat, nrm, spec, occ, u, v = parts
    weather = 0.86 + 0.14 * (0.5 + 0.25 * np.sin(u * 0.9 + 1.3 * np.sin(v * 0.4)) + 0.25 * np.sin(v * 1.7 - u * 0.3))
    albedo = np.zeros(u.shape + (3,))
    albedo[mat == 0] = STEEL
    albedo[mat == 1] = team_albedo
    albedo[mat == 2] = DARK
    albedo[mat == 3] = RUST
    ndl = np.clip((nrm * LIGHT_DIR).sum(-1), 0, 1)[..., None]
    ndf = np.clip((nrm * FILL_DIR).sum(-1), 0, 1)[..., None]
    sky = (0.55 + 0.45 * nrm[..., 2])[..., None]
    light = KEY * ndl + FILL * ndf + SKY * sky
    col = albedo * light * (weather * occ)[..., None] * gain + (spec * (mat == 1))[..., None]
    return col


def render(crop, team_albedo, gain):
    parts = scene(crop)
    cov = parts[0]
    col = shade(parts, team_albedo, gain)
    a = cov.astype(np.float64)
    pm = col * a[..., None]
    pm = pm.reshape(H, SS, W, SS, 3).mean(axis=(1, 3))
    al = a.reshape(H, SS, W, SS).mean(axis=(1, 3))
    return pm, al, parts


def encode(pm, al, path):
    straight = np.where(al[..., None] > 1e-4, pm / np.maximum(al[..., None], 1e-4), 0.0)
    rgb = np.round(to_srgb(straight) * 255).astype(np.uint8)
    a8 = np.round(al * 255).astype(np.uint8)
    rgb[a8 == 0] = 0
    Image.fromarray(np.dstack([rgb, a8]), "RGBA").save(path, optimize=True)
    return straight


def main(out):
    sentinel = hex_lin(SENTINEL_MID)
    for crop in ("hull", "dome"):
        # One gain per crop, shared by every render of it, so the brightest sentinel sample stays at 0.97.
        pm, al, parts = render(crop, sentinel, 1.0)
        m = parts[1] == 1
        peak = shade(parts, sentinel, 1.0)[m][:, [0, 2]].max()
        gain = 0.97 / peak
        pm, al, parts = render(crop, sentinel, gain)
        straight = encode(pm, al, "%s/src_%s.png" % (out, crop))
        print(crop, "gain %.3f" % gain, "sentinel peak %.4f" % straight[parts[1].reshape(H, SS, W, SS)[:, 0, :, 0] == 1].max())
        for name, hexmid in TARGETS.items():
            tpm, tal, _ = render(crop, hex_lin(hexmid), gain)
            encode(tpm, tal, "%s/truth_%s_%s.png" % (out, name, crop))


if __name__ == "__main__":
    main(sys.argv[1])
