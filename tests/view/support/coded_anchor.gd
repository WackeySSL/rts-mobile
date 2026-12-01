extends RefCounted
## The anchoring of a ring's coded quads (plan P771): at each puff's birth the quad that is its
## flame (or glow) has its base edge's middle on the puff's point.


## How many puffs of `ring` whose style is one of `styles` (all, when empty) have, planned at their
## own birth, a coded quad of age 0 with its base within `within` px of the puff's point: returns
## `[puffs checked, puffs anchored]`.
static func anchored(ring: FxRing, styles: Array = [], within: float = 1.0) -> Array[int]:
	var checked: int = 0
	var found: int = 0
	for slot: int in ring.count():
		if not styles.is_empty() and not styles.has(ring.puff_style(slot)):
			continue
		var spot: Vector2 = ring.puff_at(slot)
		ring.plan(ring.puff_born(slot))
		checked += 1
		for index: int in ring.quad_count():
			if ring.coded_mode(ring.quad_kind(index)) == 0 or ring.quad_age(index) > 0.0:
				continue
			if ring.quad_base(index).distance_to(spot) < within:
				found += 1
				break
	return [checked, found]
