class_name FxLook
extends RefCounted
## SPIKE (FX1, not for merge): which look the fire, smoke and craters take. "before" is today's
## art; "a" draws the damage, collapse and hit puffs with procedural shaders; "b" with flipbooks
## baked by tools/prerender. View only: the rings, their births and their timing are unchanged.

static var route: String = "before"


static func shaders() -> bool:
	return route == "a"


static func baked() -> bool:
	return route == "b"


static func changed() -> bool:
	return route != "before"
