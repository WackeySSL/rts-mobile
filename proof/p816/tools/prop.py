#!/usr/bin/env python3
"""Projection script for the brine intake prop and its shadow (P816). Not part of the repo."""
import math, sys
OUT = sys.argv[1]
Z = 78.38367176906169
AX, AY = 56, 88          # the prop's anchor in its 112 x 116 canvas
SX, SY = 56, 31          # the shadow's anchor in its 140 x 72 canvas
SHADOW_LEN = 0.8         # a cast shadow reaches 0.8 x the height along +gx

def f(v):
    r = round(v, 1)
    return str(int(r)) if r == int(r) else f"{r:.1f}"
def pts(ps): return " ".join(f"{f(x)},{f(y)}" for x, y in ps)
def P(x, y, z, ax=AX, ay=AY): return (ax + (x - y) * 64, ay + (x + y) * 32 - z * Z)

OUTLINE = "#4A4C4A"
def poly(ps, fill, stroke=OUTLINE, extra=""):
    return f'<polygon points="{pts(ps)}" fill="{fill}" stroke="{stroke}"{extra}/>\n'

def box(x, y, z, sx, sy, sz, top, left, right, top_edge=None):
    x0, x1, y0, y1, z0, z1 = x - sx/2, x + sx/2, y - sy/2, y + sy/2, z, z + sz
    s = poly([P(x0,y1,z0),P(x1,y1,z0),P(x1,y1,z1),P(x0,y1,z1)], left)    # +y face (screen left, lit)
    s += poly([P(x1,y1,z0),P(x1,y0,z0),P(x1,y0,z1),P(x1,y1,z1)], right)  # +x face (screen right, shade)
    s += poly([P(x0,y0,z1),P(x1,y0,z1),P(x1,y1,z1),P(x0,y1,z1)], top, top_edge or OUTLINE)
    return s

def prism(cx, cy, z0, r, h, sides, top, lit, shade):
    ring = [(cx + r*math.cos(2*math.pi*(i+0.5)/sides), cy + r*math.sin(2*math.pi*(i+0.5)/sides)) for i in range(sides)]
    faces = []
    for i in range(sides):
        a = 2*math.pi*(i+1)/sides
        nx, ny = math.cos(a), math.sin(a)
        if nx + ny <= 0:
            continue
        col = lit if ny >= nx else shade   # facing +y (screen left) lit, facing +x shaded
        (x0, y0), (x1, y1) = ring[i], ring[(i+1) % sides]
        faces.append((nx+ny, poly([P(x0,y0,z0),P(x1,y1,z0),P(x1,y1,z0+h),P(x0,y0,z0+h)], col)))
    s = "".join(face for _, face in sorted(faces, key=lambda t: t[0]))
    s += poly([P(x, y, z0+h) for x, y in ring], top)
    return s, ring

def mix(a, b, t):
    ca = [int(a[i:i+2], 16) for i in (1, 3, 5)]; cb = [int(b[i:i+2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(ca[i] + (cb[i]-ca[i])*t):02X}" for i in range(3))

def rod(a, b, width, col, edge=OUTLINE):
    pa, pb = P(*a), P(*b)
    return (f'<polyline points="{pts([pa, pb])}" fill="none" stroke="{edge}" stroke-width="{width+2}" stroke-linecap="round"/>\n'
            f'<polyline points="{pts([pa, pb])}" fill="none" stroke="{col}" stroke-width="{width}" stroke-linecap="round"/>\n')

# --- the prop
s = ('<!-- Brine intake: a neutral prop on a lithium brine field, anchored at the middle of its pad, no team colour. -->\n'
     '<!-- Silhouette: A square pale concrete pad carries a white ceramic well casing with a pale brine-green band and a small grey pump head on its cap; a pipe leaves the casing to the south-east and bends down into a low trough of pale brine at the corner of the pad. -->\n'
     '<svg xmlns="http://www.w3.org/2000/svg" width="112" height="116" viewBox="0 0 112 116">\n<g stroke-width="2" stroke-linejoin="round">\n')
s += box(0, 0, 0, 0.78, 0.78, 0.1, "#D3D0C6", "#ADA99D", "#86827A", "#E4E2DB")
s += box(0.2, 0.2, 0.1, 0.24, 0.2, 0.06, "#B9D6D1", "#C8C4B8", "#9F9B90")            # the trough, brine on top
s += f'<ellipse cx="{f(P(0.17,0.19,0.16)[0])}" cy="{f(P(0.17,0.19,0.16)[1])}" rx="4" ry="1.4" fill="#EAF5F3"/>\n'
low, _ = prism(-0.1, -0.08, 0.1, 0.14, 0.24, 12, "#F4F5F2", "#E9ECEA", "#B9BEBC")
s += low
band, _ = prism(-0.1, -0.08, 0.34, 0.15, 0.07, 12, "#D6E6E3", "#C4DCD8", "#97B3AE")
s += band
high, _ = prism(-0.1, -0.08, 0.41, 0.14, 0.15, 12, "#F4F5F2", "#E9ECEA", "#B9BEBC")
s += high
s += box(-0.1, -0.08, 0.56, 0.16, 0.13, 0.08, "#C4C9CC", "#A4AAAE", "#7E8488")      # pump head
s += rod((-0.1+0.12, -0.08+0.05, 0.3), (0.2, 0.17, 0.3), 4, "#C9CED0")              # pipe out to the south-east
s += rod((0.2, 0.17, 0.3), (0.2, 0.18, 0.19), 4, "#C9CED0")                          # and down to the trough
s += '</g>\n</svg>\n'
open(f"{OUT}/brine_intake.svg", "w").write(s)

# --- the shadow: the hull of each solid's footprint and its footprint shifted 0.8 x its height along +gx
def hull(points):
    points = sorted(set(points))
    if len(points) <= 2: return points
    def cross(o, a, b): return (a[0]-o[0])*(b[1]-o[1]) - (a[1]-o[1])*(b[0]-o[0])
    lo, up = [], []
    for p in points:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0: lo.pop()
        lo.append(p)
    for p in reversed(points):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0: up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]

def cast(foot, h):
    pts_g = foot + [(x + SHADOW_LEN*h, y) for x, y in foot]
    return [P(x, y, 0, SX, SY) for x, y in hull([(round(x, 4), round(y, 4)) for x, y in pts_g])]

def sq(x, y, sx, sy): return [(x-sx/2, y-sy/2), (x+sx/2, y-sy/2), (x+sx/2, y+sy/2), (x-sx/2, y+sy/2)]
circle = [(-0.1 + 0.15*math.cos(2*math.pi*i/12), -0.08 + 0.15*math.sin(2*math.pi*i/12)) for i in range(12)]
s = ('<!-- Brine intake shadow: the cast shadow of the brine intake, black at 35 percent as one group, same anchor as the intake. -->\n'
     '<!-- Silhouette: The shadow of the well casing and its pump head, a short broad band falling to the south-east from the pad, the pipe\'s thin line beside it, over a pad of three stepped rings and a contact line round the base, in the same group. -->\n'
     '<svg xmlns="http://www.w3.org/2000/svg" width="140" height="72" viewBox="0 0 140 72">\n<g opacity="0.35" fill="#000000">\n')
for k, grow in enumerate([0.06, 0.04, 0.02]):
    s += f'<polygon points="{pts([P(x,y,0,SX,SY) for x, y in sq(0,0,0.78+grow,0.78+grow)])}" fill-opacity="0.3"/>\n'
s += f'<polygon points="{pts([P(x,y,0,SX,SY) for x, y in sq(0,0,0.78,0.78)])}" fill="none" stroke="#000000" stroke-width="2" stroke-linejoin="round"/>\n'
s += f'<polygon points="{pts(cast(sq(0,0,0.78,0.78), 0.1))}"/>\n'
s += f'<polygon points="{pts(cast(circle, 0.64))}"/>\n'
s += f'<polygon points="{pts(cast(sq(-0.1,-0.08,0.16,0.13), 0.64))}"/>\n'
s += f'<polygon points="{pts(cast(sq(0.2,0.2,0.24,0.2), 0.16))}"/>\n'
pa, pb = P(0.02 + SHADOW_LEN*0.3, -0.03, 0, SX, SY), P(0.2 + SHADOW_LEN*0.3, 0.17, 0, SX, SY)
s += f'<polyline points="{pts([pa, pb])}" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round"/>\n'
s += '</g>\n</svg>\n'
open(f"{OUT}/brine_intake_shadow.svg", "w").write(s)
print("prop ok")
