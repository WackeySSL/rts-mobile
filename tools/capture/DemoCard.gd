class_name DemoCard
extends Resource
## An overlay card of a demo (plan row V1, ADR 0058 section 6): a lower third with a title and a
## line, shown from `from_tick` up to `to_tick`. Plain English text (the store video is English);
## the title and end cards of the video are row V3's card scene. Tools only.

@export var from_tick: int = 0
@export var to_tick: int = 60
@export var title: String = ""
@export var line: String = ""
## The bar beside the title: Ironward orange, Facet cyan or the ink.
@export var accent: Color = Color8(240, 238, 232)


func shows_at(tick: int) -> bool:
	return tick >= from_tick and tick < to_tick
