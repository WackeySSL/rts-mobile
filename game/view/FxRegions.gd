class_name FxRegions
extends RefCounted
## The effect flipbooks' table (ADR 0059 section 3, plan row P760): each kind's strip of `FRAMES`
## square cells of `CELL` texels, baked by `tools/prerender/bake_fx.gd` into `DIR/<kind>.png`, and
## its base anchor: the texel of a cell that the game puts on the puff's source point (a burning
## point, a roof emitter, the ground point of a blast; ADR 0059 section 1). The anchors are the
## models' (`BakeFxModel.anchor_px`), copied here so the game reads no tool file; a test holds the
## two equal. P762 lists the kinds (smoke, soot, dust, explosion smoke). View only, all static.

const DIR: String = "res://assets/art/fx"
const CELL: int = 96
const FRAMES: int = 16
## Kind -> its base anchor, texels from its cell's top left.
const ANCHORS: Dictionary[StringName, Vector2] = {
	&"explosion_smoke": Vector2(48.0, 82.56),  # P762e: the smoke of a blast (ADR 0059 section 1).
	&"smoke": Vector2(48.0, 82.56),  # P762: rising grey smoke.
	&"soot": Vector2(48.0, 82.56),  # P762: the dark smoke of a burning point.
	&"dust": Vector2(48.0, 82.56),  # P762: dust thrown up from the ground.
}


static func has_kind(kind: StringName) -> bool:
	return ANCHORS.has(kind)


static func path(kind: StringName) -> String:
	return DIR.path_join("%s.png" % kind)


## Frame `frame`'s cell in its strip.
static func region(frame: int) -> Rect2i:
	return Rect2i(clampi(frame, 0, FRAMES - 1) * CELL, 0, CELL, CELL)


## The cell of a flipbook played once over its life, `t` = age / life (0 to 1, clamped):
## `floor(t * frames)`, at most the last. The one rule of `FxRing` (its once-over kinds) and of
## `EffectsLayer.flipbook_frame`; `frames` is `FRAMES` for the strips of this table.
static func once_frame(t: float, frames: int = FRAMES) -> int:
	return clampi(floori(t * float(frames)), 0, frames - 1)


static func anchor(kind: StringName) -> Vector2:
	return ANCHORS.get(kind, Vector2(CELL, CELL) * 0.5)
