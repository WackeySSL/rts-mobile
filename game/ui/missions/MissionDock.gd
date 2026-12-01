class_name MissionDock
extends RefCounted
## Where the mission's objective card stands (ADR 0056 section 14, plan row P710a): the tutorial
## card's dock (`GuideDock.place`, ADR 0048 section 1) and its folded tab's slot, from the same HUD
## facts CoachMark reads (HudState's unfolds and bar, the group column's count, the strike button
## and aim, the Ready chip, the pill's width). A mission has no tutorial, so the two never stand at
## once. `refresh` stands them again only when those facts or the screen changed (a packed key), so
## nothing is searched per frame but the HUD parts while one is still missing.

const FIND_EVERY: int = 30  ## Frames between looks for a missing HUD part.
const PILL_STEP_DP: float = 8.0

var hud: HudState
var strike_aim: StrikeAim
var hud_root: Node
var mirror: bool = false
var settings: MissionHudSettingsDef
## The dock and the tab's slot as last stood, base px (empty: none); `roomy` the dock's room.
var dock: Rect2 = Rect2()
var tab_slot: Rect2 = Rect2()
var roomy: bool = true

var _key: int = -1
var _shown: HudCorners.Shown = HudCorners.Shown.new()
var _columns: GroupColumn = null
var _build: BuildButton = null
var _pill: EconomyPill = null
var _next_find: int = 0


## Forgets the last key: the next `refresh` stands the dock again (a resize or a turn).
func stale() -> void:
	_key = -1


## Stands the dock again when the HUD or the screen changed; returns whether it did.
func refresh(safe: Rect2, dp: float, portrait: bool) -> bool:
	_find_hud()
	var shown: HudCorners.Shown = _shown
	shown.drawer = false
	shown.map = false
	shown.card = false
	shown.bar = false
	shown.bar_width = 0.0
	shown.bar_tall = true
	if hud != null:
		hud.fill(shown)
		hud.fill_bar(shown)
	var groups: int = _columns.item_count() if is_instance_valid(_columns) else 1
	var ready: bool = is_instance_valid(_build) and _build.ready_type >= 0
	var pill: int = ceili(_pill.size.x / dp / PILL_STEP_DP) if is_instance_valid(_pill) else 0
	var owned: bool = strike_aim != null and strike_aim.owned
	var aiming: bool = strike_aim != null and strike_aim.active
	var flags: int = (
		int(portrait)
		| int(shown.map) << 1
		| int(shown.drawer) << 2
		| int(owned) << 3
		| int(aiming) << 4
		| int(ready) << 5
		| int(shown.bar) << 6
		| int(shown.bar_tall) << 7
	)
	var key: int = flags | groups << 8 | roundi(shown.bar_width) << 16 | int(mirror) << 30
	key |= pill << 32 | (roundi(safe.size.x) & 0xFFF) << 40 | (roundi(safe.size.y) & 0xFFF) << 52
	if key == _key:
		return false
	_key = key
	var dock_shown: HudCorners.Shown = GuideDock.shown_for_dock(
		portrait, shown.map, shown.drawer, groups, owned, ready, aiming, shown.bar, shown.bar_tall
	)
	dock_shown.bar_width = shown.bar_width
	dock_shown.pill_width = pill * PILL_STEP_DP
	var rects: Dictionary[StringName, Rect2] = GuideDock.hud_for_dock(
		safe, portrait, dp, mirror, dock_shown
	)
	var values: Dictionary[StringName, float] = {
		GuideDock.MAX_WIDTH_KEY: settings.card_max_width_dp,
		GuideDock.MAX_HEIGHT_KEY: float(settings.card_max_height_pct),
	}
	dock = GuideDock.place(safe, portrait, dp, mirror, rects, values)
	tab_slot = GuideDock.tab_slot(safe, dp, mirror, rects)
	roomy = GuideDock.has_room(dock, dp)
	return true


## Looks for the group column, BUILD and the pill under `hud_root` while one is missing.
func _find_hud() -> void:
	if hud_root == null:
		return
	if is_instance_valid(_columns) and is_instance_valid(_build) and is_instance_valid(_pill):
		return
	var frame: int = Engine.get_process_frames()
	if frame < _next_find:
		return
	_next_find = frame + FIND_EVERY
	_columns = _first(GroupColumn) as GroupColumn
	_build = _first(BuildButton) as BuildButton
	_pill = _first(EconomyPill) as EconomyPill


func _first(type: Script) -> Node:
	for node: Node in hud_root.find_children("*", type.get_global_name(), true, false):
		return node
	return null
