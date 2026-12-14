extends RefCounted
## Which `HudCorners` parts the guide sweep counts against the card and its tab (P619c): a part
## counts only while the player can see it. Its node (`NODES`, found under the HUD layer) must be
## visible in the tree and its modulate's alpha, times its parents', above 0. The pause menu fades
## the whole HUD to alpha 0 (P124b), so under it no part counts; a part the player sees still does.
## The slots `GuideDock` keeps free whether or not something shows in them (the attack toast, the
## enemy sweep's badge and line, the full map sideways: ADR 0048 section 1) count while their node
## is not faded, shown or not, so the card still keeps off an empty reserved slot.

## The node that shows each part, by name under the HUD layer.
const NODES: Dictionary[StringName, String] = {
	HudCorners.PILL: "EconomyPill",
	HudCorners.SCOPE: "RadarScope",
	HudCorners.TOAST: "AttackToast",
	HudCorners.BUILD: "BuildButton",
	HudCorners.READY: "ReadyChip",
	HudCorners.STRIKE: "StrikeControls",
	HudCorners.STRIKE_ROW: "StrikeControls",
	HudCorners.REVEAL: "RevealBadge",
	HudCorners.REVEAL_LINE: "RevealBadge",
	HudCorners.BAR: "CommandBar",
	HudCorners.MAP: "RadarMap",
	HudCorners.MAP_HEAD: "RadarMap",
	HudCorners.MAP_BOX: "RadarMap",
	HudCorners.CARD: "EconomyCard",
	HudCorners.DRAWER: "BuildSidebar",
}
## The slots the dock keeps free whether or not their part shows.
const RESERVED: Array[StringName] = [
	HudCorners.TOAST,
	HudCorners.REVEAL,
	HudCorners.REVEAL_LINE,
	HudCorners.MAP,
	HudCorners.MAP_HEAD,
	HudCorners.MAP_BOX,
]


## The entries of `parts` (a part's name to its rect) whose part the player can see under `layer`.
## A part with no node in `NODES`, or none under `layer`, counts as before.
static func seen(
	layer: Node, parts: Dictionary[StringName, Rect2]
) -> Dictionary[StringName, Rect2]:
	var out: Dictionary[StringName, Rect2] = {}
	for part: StringName in parts:
		var node: CanvasItem = null
		if NODES.has(part):
			node = layer.find_child(NODES[part], true, false) as CanvasItem
		if node == null or _counts(node, RESERVED.has(part)):
			out[part] = parts[part]
	return out


static func _counts(node: CanvasItem, reserved: bool) -> bool:
	if not reserved and not node.is_visible_in_tree():
		return false
	return alpha(node) > 0.0


## The node's modulate alpha times its parents' (up to the first parent that is no canvas item).
static func alpha(node: CanvasItem) -> float:
	var out: float = 1.0
	var at: Node = node
	while at is CanvasItem:
		out *= (at as CanvasItem).modulate.a
		at = at.get_parent()
	return out
