class_name ReliefLook
extends Resource
## How a plateau's back crest reads (plan row 241b; Michael, 2026-12-16: "the biggest fault is that
## you can't see the high ground"). View only: never loaded by `game/sim` and not in `defs_hash`.
## The instance is `res://data/relief_look.tres`, where all tuning happens; a consumer with no look
## set loads that file (`load_default`).
##
## A plateau's north and west edge has no face to show, only its crest piece. `CrestBoost`
## thickens its line by `crest_line_px` and grows its shadow on the low ground behind it to a band:
## each dark texel's alpha times `crest_shadow_gain`, capped at `crest_shadow_max`, fading upward by
## `crest_shadow_decay` a px for at most `crest_band_px`, in `crest_shadow`'s colour.

const PATH: String = "res://data/relief_look.tres"

@export var crest_shadow: Color
@export var crest_shadow_gain: float = 1.0
@export_range(0.0, 1.0) var crest_shadow_max: float = 1.0
@export_range(0.0, 1.0) var crest_shadow_decay: float = 0.0
@export_range(0, 4) var crest_line_px: int = 0
## How far (canvas px) the band reaches above the crest's own shadow; it also fades out over this
## many rows at the canvas's top edge, so a band never ends on a hard line.
@export_range(0, 32) var crest_band_px: int = 0


## The data file's look.
static func load_default() -> ReliefLook:
	return load(PATH) as ReliefLook
