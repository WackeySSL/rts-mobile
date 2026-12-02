extends RefCounted
## The anchoring of a ring's coded quads (plan P771): at each puff's birth the quad that is its
## flame (or glow) has its base edge's middle on the puff's point.

## The sprite kind each coded style of `DamageFx` is drawn as.
const DAMAGE_KIND: Dictionary[int, int] = {
	DamageFx.Style.FIRE: DamageFx.K_FIRE,
	DamageFx.Style.FIRE_BIG: DamageFx.K_FIRE,
	DamageFx.Style.FIRE_CAR: DamageFx.K_FIRE,
	DamageFx.Style.JET: DamageFx.K_JET,
	DamageFx.Style.GLOW_WEAK: DamageFx.K_GLOW,
	DamageFx.Style.GLOW_STRONG: DamageFx.K_GLOW,
	DamageFx.Style.GLOW_JET: DamageFx.K_GLOW,
	DamageFx.Style.GLOW_FAINT: DamageFx.K_GLOW,
}
## And of `CollapseFx`.
const COLLAPSE_KIND: Dictionary[int, int] = {CollapseFx.Style.FIRE: CollapseFx.K_FIRE}


## Of the puffs of `ring` whose style is a key of `kind_of`: how many have, planned at their own
## birth, a quad of the kind `kind_of` names and age 0 with its base within `within` px of the
## puff's point (a glow's middle, a flame's base edge). Returns `[puffs checked, puffs anchored]`.
## Matching the kind keeps a glow on the same point from standing in for its flame.
static func anchored(ring: FxRing, kind_of: Dictionary, within: float = 1.0) -> Array[int]:
	var checked: int = 0
	var found: int = 0
	for slot: int in ring.count():
		var style: int = ring.puff_style(slot)
		if not kind_of.has(style):
			continue
		var spot: Vector2 = ring.puff_at(slot)
		ring.plan(ring.puff_born(slot))
		checked += 1
		for index: int in ring.quad_count():
			if ring.quad_kind(index) != kind_of[style] or ring.quad_age(index) > 0.0:
				continue
			if ring.coded_mode(ring.quad_kind(index)) != 0:
				if ring.quad_base(index).distance_to(spot) < within:
					found += 1
					break
	return [checked, found]
