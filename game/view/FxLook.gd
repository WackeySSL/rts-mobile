class_name FxLook
extends RefCounted
## SPIKE (FX1, not for merge): which look the fire, smoke and craters take. "before" is today's
## art; "a" draws the damage, collapse and hit puffs with procedural shaders; "b" with flipbooks
## baked by tools/prerender; "h" (the hybrid) draws smoke, soot and dust from the flipbooks and the
## fire, glow and blasts with the shaders. View only: the rings, births and timing are unchanged.

static var route: String = "before"
## Fire on the buildings' broken parts (`FxPoints`) instead of the sheets' damage points.
static var broken: bool = false


static func shaders() -> bool:
	return route == "a"


## Smoke, soot and dust come from the flipbooks (B and the hybrid).
static func baked() -> bool:
	return route == "b" or route == "h"


## Fire, glow and blasts are drawn by the fire shader (A and the hybrid).
static func fire_shader() -> bool:
	return route == "a" or route == "h"


static func changed() -> bool:
	return route != "before"
