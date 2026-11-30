#!/usr/bin/env python3
"""The pumpjack of an oil field (plan row P830): the frames of one nod and the cast shadow, as SVG.

Drawn like the wellhead (STYLE.md "Fields"): the generator's units (tiles), the dimetric projection
of ADR 0023 at 2x and the rules of "Light" (three tones from a face's world normal, 2 px edges, a
dark edge of 0.45 of the mid tone on sides and the top tone 40 % towards white on tops; the cast
shadow dropped 0.8 x the height towards +gx, black at 35 % as one group). The pad, its anchor (the
middle of the pad on the ground) and the shadow's occlusion rings are the wellhead's.

Local axes: u runs along the walking beam, which is the screen's left to right (gx - gy), w across
it towards the viewer (gx + gy), z up. So the beam nods in the plane the camera sees face on.
The beam's angle follows the crank: a pitman of fixed length joins the crank pin to the beam's tail.

Usage: python3 -I tools/fieldart/gen_pumpjack.py assets/art/svg/fields
Writes pumpjack_f00.svg to pumpjack_f11.svg and pumpjack_shadow.svg (12 frames by default; --frames N
for a trial, but the game's GroundAtlas.PUMPJACK_FRAMES is 12) and prints the canvases and anchors,
which GroundAtlas.PUMPJACK_ANCHOR and ANCHORS[PUMPJACK_SHADOW] (half of them, imported at 0.5) and
STYLE.md "Fields" must match. The committed SVG is the source; this script is how it was drawn.
Python 3 standard library only; not run by CI.
"""

import math
import os
import sys

S = 1.0 / math.sqrt(2.0)
U_PX = 128.0 / math.sqrt(2.0)  # one tile along u (or w, doubled below) at 2x
W_PX = U_PX / 2.0
Z_PX = 128.0 * math.sqrt(6.0) / 4.0  # ArtRender.Z_PX
REACH = 0.8  # ArtShadow.REACH

# Materials: the mid tone (the left face). Every saturation is under 0.30 (no team colour).
CONCRETE = (0x9F, 0x9A, 0x8E)  # the wellhead's pad
STEEL = (0x5B, 0x66, 0x70)  # the wellhead's steel
STEEL_DARK = (0x47, 0x4E, 0x55)
IRON = (0x3B, 0x3F, 0x39)  # the wellhead's iron
RUST = (0x7A, 0x68, 0x58)  # the horse head: muted rust, saturation 0.28 (under 0.30 after rounding)
MOTOR = (0x7E, 0x84, 0x88)
ROD = (0xA9, 0xB1, 0xB8)

for c in (CONCRETE, STEEL, STEEL_DARK, IRON, RUST, MOTOR, ROD):
    assert (max(c) - min(c)) / max(c) < 0.30, c


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def norm(a):
    n = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


VIEW = norm((0.0, Z_PX, W_PX * 2.0 * 0.5))  # (0, 78.4, 45.3): the direction towards the viewer


def screen(p):
    return (p[0] * U_PX, p[1] * W_PX - p[2] * Z_PX)


def rot(p, pivot, angle):
    """`p` turned by `angle` (radians, + lifts the +u end) about the w axis through `pivot`."""
    du, dz = p[0] - pivot[0], p[2] - pivot[2]
    c, s = math.cos(angle), math.sin(angle)
    return (pivot[0] + du * c - dz * s, p[1], pivot[2] + du * s + dz * c)


class Solid:
    def __init__(self, faces, colour, shadow=True, bias=0.0):
        self.faces = faces  # lists of 3D points, any winding
        self.colour = colour
        self.shadow = shadow
        self.bias = bias
        pts = [p for f in faces for p in f]
        self.centre = tuple(sum(p[i] for p in pts) / len(pts) for i in range(3))

    def points(self):
        return [p for f in self.faces for p in f]

    def depth(self):
        return dot(self.centre, VIEW) + self.bias


def prism(profile, w0, w1, colour, transform=lambda p: p, shadow=True, bias=0.0):
    """A profile in the (u, z) plane (convex, any winding) extruded from w0 to w1."""
    back = [transform((u, w0, z)) for u, z in profile]
    front = [transform((u, w1, z)) for u, z in profile]
    faces = [back, front]
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        faces.append([back[i], back[j], front[j], front[i]])
    return Solid(faces, colour, shadow, bias)


def box(u0, u1, w0, w1, z0, z1, colour, transform=lambda p: p, shadow=True, bias=0.0):
    return prism([(u0, z0), (u1, z0), (u1, z1), (u0, z1)], w0, w1, colour, transform, shadow, bias)


def bar(a, b, w0, w1, thick, colour, shadow=True, bias=0.0):
    """A flat bar in the (u, z) plane from a to b ((u, z) points), `thick` across, w0 to w1."""
    du, dz = b[0] - a[0], b[1] - a[1]
    n = math.hypot(du, dz) or 1.0
    ou, oz = -dz / n * thick / 2.0, du / n * thick / 2.0
    prof = [(a[0] + ou, a[1] + oz), (b[0] + ou, b[1] + oz), (b[0] - ou, b[1] - oz), (a[0] - ou, a[1] - oz)]
    return prism(prof, w0, w1, colour, shadow=shadow, bias=bias)


def pad():
    r = 0.39  # half the side, in gx and gy (0.78 tile square, the wellhead's)
    corners = [(gx, gy) for gx, gy in ((-r, -r), (r, -r), (r, r), (-r, r))]
    loc = [(S * (gx - gy), S * (gx + gy)) for gx, gy in corners]
    bottom = [(u, w, 0.0) for u, w in loc]
    top = [(u, w, 0.0995) for u, w in loc]
    faces = [bottom, top] + [[bottom[i], bottom[(i + 1) % 4], top[(i + 1) % 4], top[i]] for i in range(4)]
    return Solid(faces, CONCRETE, shadow=True, bias=-100.0)


# The machine, in tiles. The beam's pivot (the saddle bearing on the samson post):
PIVOT = (-0.02, 0.0, 0.80)
BEAM_FRONT, BEAM_TAIL = 0.36, -0.38  # along the beam from the pivot
HEAD_R = 0.47  # the horse head's arc, centred on the pivot, so the bridle hangs plumb
CRANK = (-0.38, 0.0, 0.32)
CRANK_R = 0.11
WELL_U = PIVOT[0] + HEAD_R  # the polished rod and the stuffing box stand under the arc's tangent


def tail_point(theta):
    return rot((PIVOT[0] + BEAM_TAIL, 0.0, PIVOT[2] + 0.0), PIVOT, theta)


def pin_point(phi):
    return (CRANK[0] + CRANK_R * math.cos(phi), 0.0, CRANK[2] + CRANK_R * math.sin(phi))


PITMAN = math.dist((pin_point(0.0)[0], pin_point(0.0)[2]), (tail_point(0.0)[0], tail_point(0.0)[2]))


def beam_angle(phi):
    """The beam's angle when the crank is at `phi`: the pitman keeps its length (bisection)."""
    pin = pin_point(phi)

    def err(theta):
        t = tail_point(theta)
        return math.hypot(t[0] - pin[0], t[2] - pin[2]) - PITMAN

    lo, hi = -0.6, 0.6
    for _ in range(60):
        mid = (lo + hi) / 2.0
        if err(lo) * err(mid) <= 0:
            hi = mid
        else:
            lo = mid
    return (lo + hi) / 2.0


def machine(phi):
    theta = beam_angle(phi)
    turn = lambda p: rot(p, PIVOT, theta)
    solids = [pad()]
    # Skid and gearbox on the pad, the motor at the tail.
    solids.append(box(-0.47, 0.30, -0.09, 0.09, 0.0995, 0.15, STEEL_DARK))
    solids.append(box(-0.47, -0.30, -0.07, 0.07, 0.15, 0.36, STEEL))
    solids.append(box(-0.55, -0.47, -0.06, 0.06, 0.0995, 0.26, MOTOR))
    # Samson post: two A-frames, one each side, meeting under the saddle.
    for w in (-0.075, 0.075):
        for foot in (-0.17, 0.13):
            solids.append(bar((foot, 0.15), (PIVOT[0], PIVOT[2] - 0.02), w - 0.017, w + 0.017, 0.035, STEEL))
    solids.append(box(PIVOT[0] - 0.04, PIVOT[0] + 0.04, -0.09, 0.09, PIVOT[2] - 0.035, PIVOT[2], IRON))
    # Cranks with their counterweights, one each side of the gearbox, and the pitmans.
    pin = pin_point(phi)
    for w0, w1 in ((-0.115, -0.085), (0.085, 0.115)):
        arm = [(CRANK[0] + r * math.cos(phi + a), CRANK[2] + r * math.sin(phi + a))
               for r, a in ((0.03, -1.2), (0.03, 1.2), (0.13, 0.25), (0.13, -0.25))]
        solids.append(prism(arm, w0, w1, IRON))
        back = phi + math.pi
        # The counterweight: one sector of an annulus opposite the pin, the classic crank weight.
        weight = [(CRANK[0] + 0.07 * math.cos(back + a), CRANK[2] + 0.07 * math.sin(back + a)) for a in (0.7, -0.7)]
        weight += [(CRANK[0] + 0.17 * math.cos(back + a), CRANK[2] + 0.17 * math.sin(back + a))
                   for a in (-0.7, -0.35, 0.0, 0.35, 0.7)]
        solids.append(prism(weight, w0 - 0.012, w1 + 0.012, IRON, bias=0.5))
    tail = tail_point(theta)
    for w0, w1 in ((-0.105, -0.085), (0.085, 0.105)):
        solids.append(bar((pin[0], pin[2]), (tail[0], tail[2]), w0, w1, 0.022, STEEL, bias=1.0))
    solids.append(box(tail[0] - 0.02, tail[0] + 0.02, -0.105, 0.105, tail[2] - 0.015, tail[2] + 0.015, STEEL_DARK,
                      bias=1.5))
    # The walking beam and the horse head, turned together about the pivot.
    solids.append(box(PIVOT[0] + BEAM_TAIL, PIVOT[0] + BEAM_FRONT, -0.028, 0.028, PIVOT[2], PIVOT[2] + 0.06,
                      STEEL_DARK, turn, bias=2.0))
    head = []
    for k in range(9):
        a = math.radians(16 - k * 7)
        head.append((PIVOT[0] + HEAD_R * math.cos(a), PIVOT[2] + HEAD_R * math.sin(a)))
    head += [(PIVOT[0] + 0.40 * math.cos(math.radians(-40)), PIVOT[2] + 0.40 * math.sin(math.radians(-40))),
             (PIVOT[0] + 0.33, PIVOT[2] + 0.02), (PIVOT[0] + 0.34, PIVOT[2] + 0.11)]
    solids.append(prism(head, -0.05, 0.05, RUST, turn, bias=2.5))
    # Bridle, carrier bar and polished rod into the stuffing box (rods: no shadow).
    carrier = PIVOT[2] - 0.31 + HEAD_R * theta
    solids.append(box(WELL_U - 0.006, WELL_U + 0.006, -0.03, -0.02, carrier, PIVOT[2], IRON, shadow=False, bias=3.0))
    solids.append(box(WELL_U - 0.006, WELL_U + 0.006, 0.02, 0.03, carrier, PIVOT[2], IRON, shadow=False, bias=3.0))
    solids.append(box(WELL_U - 0.045, WELL_U + 0.045, -0.035, 0.035, carrier - 0.025, carrier, IRON, shadow=False,
                      bias=3.0))
    solids.append(box(WELL_U - 0.011, WELL_U + 0.011, -0.011, 0.011, 0.24, carrier - 0.025, ROD, shadow=False,
                      bias=2.9))
    solids.append(box(WELL_U - 0.045, WELL_U + 0.045, -0.045, 0.045, 0.0995, 0.24, STEEL))
    solids.append(box(WELL_U - 0.06, WELL_U + 0.06, -0.06, 0.06, 0.17, 0.195, STEEL_DARK, bias=0.1))
    return solids, theta


def tone(colour, n):
    nx = S * (n[0] + n[1])
    ny = S * (n[1] - n[0])
    f = 0.72 + 0.28 * n[2] - 0.10 * nx + 0.10 * ny
    top = f >= 0.915
    f = 1.0 if top else max(f, 0.62)
    fill = tuple(min(255, round(c * f / 0.82)) for c in colour)
    if top:
        edge = tuple(round(c + (255 - c) * 0.4) for c in fill)
    else:
        edge = tuple(round(c * 0.45) for c in colour)
    return fill, edge


def hexc(c):
    return "#%02X%02X%02X" % c


def faces_drawn(solid):
    out = []
    for face in solid.faces:
        n = norm(cross(sub(face[1], face[0]), sub(face[2], face[0])))
        fc = tuple(sum(p[i] for p in face) / len(face) for i in range(3))
        if dot(n, sub(fc, solid.centre)) < 0:
            n = (-n[0], -n[1], -n[2])
        if dot(n, VIEW) <= 1e-6:
            continue
        out.append((face, n))
    # Within a convex solid the visible faces do not overlap; draw the tops last for clean edges.
    out.sort(key=lambda fn: fn[1][2])
    return out


def hull(points):
    pts = sorted(set(points))
    if len(pts) <= 2:
        return pts

    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and turn(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and turn(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def dropped(p):
    gx, gy = S * (p[0] + p[1]), S * (p[1] - p[0])
    gx += REACH * p[2]
    return (S * (gx - gy), S * (gx + gy), 0.0)


def fmt(v):
    s = "%.1f" % v
    return s[:-2] if s.endswith(".0") else s


def poly(pts, origin, attrs=""):
    xy = " ".join("%s,%s" % (fmt(origin[0] + x), fmt(origin[1] + y)) for x, y in pts)
    return '<polygon points="%s"%s/>' % (xy, attrs)


BODY_NOTE = ("<!-- Pumpjack: the neutral prop of an oil field, frame %d of %d of one slow nod, anchored at the middle "
             "of its pad, no team colour. -->\n<!-- Silhouette: The wellhead's square concrete pad carries a steel skid "
             "with a grey motor box and a gearbox at its tail, two A-frame samson posts under a dark walking beam, a "
             "muted rust horse head at its front end whose bridle and polished rod drop into a small stuffing box, and "
             "two iron cranks with heavy counterweights at the tail, turning, joined to the beam by two pitman arms. -->")
SHADOW_NOTE = ("<!-- Pumpjack shadow: the cast shadow of the pumpjack (the beam level), black at 35 percent as one "
               "group, same anchor as the pumpjack. -->\n<!-- Silhouette: The wellhead's pad shadow and rings, and a "
               "long low shadow of the beam, the samson posts and the horse head falling to the south-east, with the "
               "gearbox, motor and counterweights as blocks at its tail. -->")


def main():
    out = sys.argv[1]
    frames = int(sys.argv[sys.argv.index("--frames") + 1]) if "--frames" in sys.argv else 12
    os.makedirs(out, exist_ok=True)
    poses = [machine(2.0 * math.pi * k / frames + math.pi / 2.0) for k in range(frames)]
    # One canvas for every frame: the union of their bounds, the anchor on whole px.
    xs, ys = [], []
    for solids, _ in poses:
        for so in solids:
            for p in so.points():
                x, y = screen(p)
                xs.append(x)
                ys.append(y)
    margin = 3.0  # 2 px clear of the 1 px edge stroke past the points
    ax, ay = math.ceil(-min(xs) + margin), math.ceil(-min(ys) + margin)
    width, height = math.ceil(ax + max(xs) + margin), math.ceil(ay + max(ys) + margin)
    width += width % 2
    height += height % 2
    for k, (solids, theta) in enumerate(poses):
        lines = [BODY_NOTE % (k + 1, frames),
                 '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
                 % (width, height, width, height),
                 '<g stroke-width="2" stroke-linejoin="round">']
        for so in sorted(solids, key=Solid.depth):
            for face, n in faces_drawn(so):
                fill, edge = tone(so.colour, n)
                lines.append(poly([screen(p) for p in face], (ax, ay),
                                  ' fill="%s" stroke="%s"' % (hexc(fill), hexc(edge))))
        lines += ["</g>", "</svg>", ""]
        with open(os.path.join(out, "pumpjack_f%02d.svg" % k), "w") as f:
            f.write("\n".join(lines))
    # The shadow: the beam level (the mid pose), one hull per solid that casts.
    level = min(range(frames), key=lambda k: abs(poses[k][1]))
    solids = poses[level][0]
    shapes = []
    for so in solids:
        if not so.shadow:
            continue
        shapes.append(hull([screen(dropped(p)) for p in so.points()]))
    sx = [x for h in shapes for x, _ in h]
    sy = [y for h in shapes for _, y in h]
    rings = 6.0  # the wellhead's rings reach 4.5 px past the pad, its contact line 0
    sax = math.ceil(max(-min(sx), 49.9 + rings) + margin)
    say = math.ceil(max(-min(sy), 24.95 + rings) + margin)
    sw = math.ceil(sax + max(max(sx), 49.9 + rings) + margin)
    sh = math.ceil(say + max(max(sy), 24.95 + rings) + margin)
    sw += sw % 2
    sh += sh % 2
    lines = [SHADOW_NOTE, '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
             % (sw, sh, sw, sh), '<g opacity="0.35" fill="#000000">']
    for grow in (4.4, 2.9, 1.5):  # the wellhead's three stepped rings round its pad
        hw, hh = 49.9 + grow, 24.95 + grow / 2.0
        lines.append(poly([(-hw, 0), (0, -hh), (hw, 0), (0, hh)], (sax, say), ' fill-opacity="0.3"'))
    lines.append(poly([(-49.9, 0), (0, -24.95), (49.9, 0), (0, 24.95)], (sax, say),
                      ' fill="none" stroke="#000000" stroke-width="2" stroke-linejoin="round"'))
    for h in shapes:
        lines.append(poly(h, (sax, say)))
    lines += ["</g>", "</svg>", ""]
    with open(os.path.join(out, "pumpjack_shadow.svg"), "w") as f:
        f.write("\n".join(lines))
    print("frames %d, body %dx%d anchor (%d, %d), shadow %dx%d anchor (%d, %d), beam %+.1f..%+.1f deg" % (
        frames, width, height, ax, ay, sw, sh, sax, say,
        math.degrees(min(t for _, t in poses)), math.degrees(max(t for _, t in poses))))


if __name__ == "__main__":
    main()
