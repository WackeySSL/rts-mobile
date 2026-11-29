class_name OwnedIds
extends Resource
## The art ids the pre-render owns (ADR 0053 section 5, one list): for these `tools/artgen` writes
## the sheet with `.png` frame and card paths and no SVG frame or card, and `tools/prerender` writes
## the PNGs. Empty until the first building batch (P644b), so the shipped art is all SVG.

const PATH: String = "res://tools/prerender/owned.tres"

@export var ids: PackedStringArray = PackedStringArray()


## The owned ids of `path`; empty, with no error, when there is no file there.
static func read(path: String = PATH) -> PackedStringArray:
	var found: OwnedIds = load(path) as OwnedIds if ResourceLoader.exists(path) else null
	return found.ids if found != null else PackedStringArray()
