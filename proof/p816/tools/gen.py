#!/usr/bin/env python3
"""Projection script for the brine field art (P816). Not part of the repo: the SVGs are the source."""
import math, random, sys
OUT = sys.argv[1]
Z = 78.38367176906169

def f(v): return f"{v:.1f}".rstrip('0').rstrip('.') if abs(v - round(v)) > 1e-9 else str(int(round(v)))
def pts(ps): return " ".join(f"{f(x)},{f(y)}" for x, y in ps)

def cell(u, v, cx=64, cy=32):  # ground coords in tiles (-0.5..0.5) -> 2x px in a 128x64 cell
    return (cx + (u - v) * 64, cy + (u + v) * 32)

def blob(cu, cv, r, n, jitter, seed, squash=1.0):
    rnd = random.Random(seed)
    out = []
    for i in range(n):
        a = i * 2 * math.pi / n + rnd.uniform(-0.15, 0.15)
        rr = r * (1 + rnd.uniform(-jitter, jitter))
        out.append(cell(cu + rr * math.cos(a), cv + rr * math.sin(a) * squash))
    return out

def diamond(scale, bleed=0.0):
    h = 0.5 * scale
    ps = [cell(-h, -h), cell(h, -h), cell(h, h), cell(-h, h)]
    if bleed:
        ps = [(64, -1.3), (130.6, 32), (64, 65.3), (-2.6, 32)]
    return ps

def rounded_island(scale, seed, n=28, jitter=0.04):
    """A crust island: a diamond-ish blob in ground coords (a square in tiles), clear of the side middles."""
    rnd = random.Random(seed)
    out = []
    for i in range(n):
        t = i / n
        a = t * 2 * math.pi
        # superellipse (square-ish) in ground coords, pulled in at the side middles
        c, s = math.cos(a), math.sin(a)
        k = 0.34
        rx = abs(c) ** k * (1 if c >= 0 else -1)
        ry = abs(s) ** k * (1 if s >= 0 else -1)
        r = 0.5 * scale * (1 + rnd.uniform(-jitter, jitter))
        out.append(cell(rx * r, ry * r))
    return out

import os
DARKEN = float(os.environ.get("DARKEN", "1.0"))  # a proof variant: salt tones times this
def _dk(c):
    return "#" + "".join(f"{min(255, round(int(c[i:i+2], 16) * DARKEN)):02X}" for i in (1, 3, 5))
SALT = "#ECE9E0"; SALT_LIT = "#F7F5EF"; SALT_SHADE = "#D9D4C6"; RIDGE = "#FFFFFF"; RIDGE_SH = "#C9C2B1"
SALT, SALT_LIT, SALT_SHADE = _dk(SALT), _dk(SALT_LIT), _dk(SALT_SHADE)
BRINE = "#B9D6D1"; BRINE_DEEP = "#9FC4BF"; GLINT = "#EAF5F3"; DUST = "#D6CFBC"; CRACK = "#A59C86"
DRY_SALT = "#E6E2D5"; DRY_LIT = "#EEEBE2"; DRY_DUST = "#CEC6B0"

def header(title, sil, w=128, h=64):
    return (f'<!-- {title} -->\n<!-- Silhouette: {sil} -->\n'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n')

PANS = [(-0.22, -0.2, 0.15, 1), (0.16, -0.24, 0.13, 2), (0.24, 0.12, 0.14, 3), (-0.16, 0.2, 0.13, 4), (0.0, -0.02, 0.11, 5)]

def pans(scale, which, seed_off=0):
    s = ""
    for (u, v, r, seed) in [PANS[i] for i in which]:
        poly = blob(u * scale, v * scale, r * scale, 7, 0.18, seed + seed_off)
        s += f'<polygon points="{pts(poly)}" fill="{RIDGE}" stroke="{RIDGE}" stroke-width="3" stroke-linejoin="round"/>\n'
        s += f'<polygon points="{pts(poly)}" fill="{BRINE}" stroke="{RIDGE_SH}" stroke-width="1" stroke-linejoin="round"/>\n'
        inner = blob(u * scale + 0.01, v * scale + 0.015, r * scale * 0.55, 7, 0.15, seed + 9 + seed_off)
        s += f'<polygon points="{pts(inner)}" fill="{BRINE_DEEP}"/>\n'
        gx, gy = cell(u * scale - r * scale * 0.35, v * scale - r * scale * 0.4)
        s += f'<ellipse cx="{f(gx)}" cy="{f(gy)}" rx="3.4" ry="1.2" fill="{GLINT}"/>\n'
    return s

def write(name, text):
    open(f"{OUT}/{name}", "w").write(text)

# full: crust fills the cell, five pans of brine in white salt ridges
s = header("Brine field, full: one 128 x 64 cell of a salt flat with pans of lithium brine, drawn as an overlay.",
           "A pale salt crust that fills the whole cell and touches the middle of all four sides, so full cells run together into one white flat, with five shallow pans of pale blue-green brine, each rimmed by a raised white salt ridge, and a light glint on each pan.")
s += f'<polygon points="{pts(diamond(1, True))}" fill="{SALT}"/>\n'
# the salt crust's net of low ridges between the pans (shade under, white on top)
net = [((-0.5,-0.05),(-0.02,-0.12)),((-0.02,-0.12),(0.08,-0.5)),((-0.02,-0.12),(0.05,0.08)),((0.05,0.08),(0.5,0.0)),
       ((0.05,0.08),(-0.04,0.5)),((-0.5,0.4),(-0.3,0.02)),((0.4,-0.5),(0.38,-0.05)),((0.38,0.3),(0.5,0.5))]
for (a0, a1) in net:
    s += f'<polyline points="{pts([cell(*a0), cell(*a1)])}" fill="none" stroke="{SALT_SHADE}" stroke-width="2.4" stroke-linecap="round"/>\n'
    s += f'<polyline points="{pts([cell(a0[0]-0.008,a0[1]-0.008), cell(a1[0]-0.008,a1[1]-0.008)])}" fill="none" stroke="{SALT_LIT}" stroke-width="1.2" stroke-linecap="round"/>\n'
s += pans(1.0, [0, 1, 2, 3, 4])
s += '</svg>\n'
write("brine_full.svg", s)

# half: an island of crust clear of the sides, three smaller pans, a dust ring
s = header("Brine field, half: one 128 x 64 cell of a salt flat drawn down to a smaller crust with three pans, drawn as an overlay.",
           "A smaller pale salt crust in the middle of the cell, clear of its sides, inside a thin ring of dull dust, with three shallow pans of pale blue-green brine in raised white ridges.")
s += f'<polygon points="{pts(rounded_island(0.93, 11))}" fill="{DUST}"/>\n'
s += f'<polygon points="{pts(rounded_island(0.91, 12))}" fill="{SALT}"/>\n'
s += f'<polygon points="{pts(rounded_island(0.75, 13))}" fill="{SALT_LIT}"/>\n'
s += pans(0.72, [0, 2, 4], 20)
s += '</svg>\n'
write("brine_half.svg", s)

# dry: cracked white crust, no brine
rnd = random.Random(7)
s = header("Brine field, dry: one 128 x 64 cell of a dried salt crust with no brine, drawn as an overlay.",
           "A pale cracked salt crust in the middle of the cell, clear of its sides, broken into plates by a net of thin grey cracks, with a few raised white crust edges and no standing brine.")
s += f'<polygon points="{pts(rounded_island(0.95, 21))}" fill="{DRY_DUST}"/>\n'
s += f'<polygon points="{pts(rounded_island(0.87, 22))}" fill="{DRY_SALT}"/>\n'
s += f'<polygon points="{pts(rounded_island(0.5, 23))}" fill="{DRY_LIT}"/>\n'
# cracks: a polygonal net in ground coords
nodes = [(-0.25,-0.22),(0.05,-0.3),(0.28,-0.12),(0.22,0.2),(-0.05,0.28),(-0.3,0.08),(0.0,0.0),(0.12,-0.08),(-0.12,0.1)]
edges = [(0,6),(1,7),(2,7),(3,6),(4,8),(5,8),(6,7),(6,8),(0,1),(2,3),(4,5),(5,0)]
for a, b in edges:
    (u0, v0), (u1, v1) = nodes[a], nodes[b]
    mid = ((u0 + u1) / 2 + rnd.uniform(-0.03, 0.03), (v0 + v1) / 2 + rnd.uniform(-0.03, 0.03))
    s += f'<polyline points="{pts([cell(u0,v0), cell(*mid), cell(u1,v1)])}" fill="none" stroke="{CRACK}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>\n'
for (u, v) in [(-0.12,-0.12),(0.14,0.08),(-0.04,0.18)]:
    x, y = cell(u, v)
    s += f'<polyline points="{f(x-7)},{f(y+1)} {f(x)},{f(y-2)} {f(x+7)},{f(y+1)}" fill="none" stroke="{RIDGE}" stroke-width="2" stroke-linecap="round"/>\n'
s += '</svg>\n'
write("brine_dry.svg", s)
print("cells ok")
