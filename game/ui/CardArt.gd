class_name CardArt
extends RefCounted
## The item cards of the selection chips, the build buttons and the strike controls:
## `item_<type_id>.png` for a building the pre-render owns (ADR 0053 section 5), `.svg` for every
## type that tools/artgen still draws. Moved out of CommandBar (P860) for its line cap.

const ICON_ART: String = "res://assets/art/iso/icons/item_%s.%s"


## The item card of `type_id`: the pre-rendered PNG where there is one, else the generated SVG;
## null for a type with no card.
static func of(type_id: String) -> Texture2D:
	for ext: String in ["png", "svg"]:
		var art: String = ICON_ART % [type_id, ext]
		if ResourceLoader.exists(art):
			return load(art) as Texture2D
	return null
