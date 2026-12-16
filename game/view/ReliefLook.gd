class_name ReliefLook
extends Resource
## How the high ground reads (plan row 241b; Michael, 2026-12-16: "the biggest fault is that you
## can't see the high ground"). View only: never loaded by `game/sim` and not in `defs_hash`. The
## instance is `res://data/relief_look.tres`, where all tuning happens; a consumer with no look set
## loads that file (`load_default`). Relief is static map data, so nothing here reveals what the fog
## hides: an outline of the plateaus shows through the veil from the start of a match.
##
## - The veil (`FogLayer`): its colour over a HIGH cell and a CLIFF cell. The alpha is the fog's,
##   so a hidden plateau is a lighter field with a brighter rim inside the dark, and a seen one is
##   drawn by its own pieces as before (the veil over a lit cell is clear).
## - The minimap (`MinimapImage`): the tone of a HIGH and a CLIFF cell the player never saw.
## - The back crest (`CrestBoost`): a plateau's north and west edge has no face to show, only its
##   crest piece. Its line is thickened by `crest_line_px` and its shadow on the low ground behind
##   it grows to a band: each dark texel's alpha times `crest_shadow_gain`, capped at
##   `crest_shadow_max`, fading upward by `crest_shadow_decay` a px, in `crest_shadow`'s colour.

const PATH: String = "res://data/relief_look.tres"

@export var fog_high: Color
@export var fog_cliff: Color
@export var minimap_unexplored_high: Color
@export var minimap_unexplored_cliff: Color
@export var crest_shadow: Color
@export var crest_shadow_gain: float = 1.0
@export_range(0.0, 1.0) var crest_shadow_max: float = 1.0
@export_range(0.0, 1.0) var crest_shadow_decay: float = 0.0
@export_range(0, 4) var crest_line_px: int = 0


## The data file's look.
static func load_default() -> ReliefLook:
	return load(PATH) as ReliefLook
