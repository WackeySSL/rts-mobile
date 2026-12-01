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
## Kind -> its fill (P765, P764): the late frames' (12 to 15) visible width as a share of the cell,
## the mean width of the opaque extent (alpha above 32 of 255) over those frames, measured from the
## strips in `DIR` (`tests/view/test_life_rings_flipbook.gd` re-measures them). A quad is drawn
## 1 / fill times the width the late frames should end at, so the smoke ends as wide as its target.
const FILL: Dictionary[StringName, float] = {
	&"explosion_smoke": 0.734,
	&"smoke": 0.602,
	&"soot": 0.604,
	&"dust": 0.591,
}
## How far through a puff's life the late frames are on average (frames 12 to 15 of 16 span 0.75 to
## 1): the age at which a flipbook that replaces a life sprite is sized like the sprite was.
const LATE_T: float = 0.875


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


## The side scale of a quad of flipbook `kind` that ends as wide as a life sprite `old_px` wide did
## late in its life, when it grew over `grow` (P764): the old width at `LATE_T`, over the strip's
## fill, as a share of the cell. The flipbooks swell by themselves, so a puff keeps this scale and
## does not grow.
static func late_scale(kind: StringName, old_px: float, grow: Vector2) -> float:
	return old_px * lerpf(grow.x, grow.y, LATE_T) / (float(CELL) * FILL[kind])
