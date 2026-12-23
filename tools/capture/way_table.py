"""TEMPORARY: rows of normal_human.gd to markdown tables (mean per match)."""
import collections, json, re, sys
G = collections.defaultdict(list)
for line in sys.stdin:
    if line.startswith("E {"):
        r = json.loads(line[2:]); G[re.sub(r",(seed|human|map)=[^,]+" if len(sys.argv) > 1 else r",seed=\d+", "", r["arg"])].append(r)
def m(v): v = list(v); return sum(v) / len(v) if v else -1
def t(x): return "-" if x <= 0 else "%d:%02d" % (x / 900, x / 15 % 60)
WHY = "none full cap money kept both other".split()
print("| setting | won/lost of n | win time (min-max) | built me/foe (max) | units lost me/foe | bld lost me/foe | at 8:38 built me/foe, harvested me/foe (n) | hit at | foe wave 1, waves | foe peak | foe tankers lost | 2nd refinery (n) | harvested me/foe at the end | cap alone first blocks (n) | foe first without tanker (n), minutes without |")
print("|" + " --- |" * 15)
for a in sorted(G):
    R = G[a]; W = [r["tick"] for r in R if r["winner"] == 1]; L = [r for r in R if r["me830"] >= 0]; M = lambda k: m(r[k] for r in R)
    P = lambda k: m(r[k] for r in R if r[k] > 0)
    print("| %s | %d/%d of %d | %s (%s-%s) | %d / %d (%d) | %d / %d | %.1f / %.1f | %d / %d, %d / %d (%d) | %s | %s, %.1f | %d | %.1f | %s (%d) | %d / %d | %s (%d) | %s (%d), %.1f |" % (
        a, len(W), sum(r["winner"] == 2 for r in R), len(R), t(m(W)), t(min(W, default=0)), t(max(W, default=0)), M("me_built"), M("foe_built"), max(r["foe_built"] for r in R),
        M("me_lost_units"), M("foe_lost_units"), M("me_lost_buildings"), M("foe_lost_buildings"), m(r["me830"] for r in L), m(r["foebuilt"] for r in L), m(r["mehar"] for r in L), m(r["foehar"] for r in L), len(L),
        t(P("hit")), t(P("wave1")), M("waves"), M("peak"), M("tdead"), t(P("second")), sum(r["second"] > 0 for r in R), M("me_harvested"), M("foe_harvested"), t(P("capped")), sum(r["capped"] > 0 for r in R), t(P("zero")), sum(r["zero"] > 0 for r in R), M("dry") / 900))
print("\n| setting, at | n | foe army / cap | bank | tankers / refineries / factories / buildings | built, harvested | me army, tankers, refineries, built, harvested | infantry tab since last: " + "/".join(WHY) + " % | vehicle tab |")
print("|" + " --- |" * 9)
for a in sorted(G):
    for i in range(6):
        S = [r["s"][i] for r in G[a] if len(r["s"]) > i]
        if not S: continue
        c = [m(s[k] for s in S) for k in range(14)]; w = [sum(s[14][k] for s in S) for k in range(14)]
        q = ["/".join("%d" % round(100 * x / max(sum(h), 1)) for x in h) for h in (w[:7], w[7:])]
        print("| %s, %d:00 | %d | %d / %d | %d | %.1f / %.1f / %.1f / %.1f | %d, %d | %d, %.1f, %.1f, %d, %d | %s | %s |" % ((a, 3 + i, len(S)) + tuple(c) + tuple(q)))
