class_name GuideHudDock
extends RefCounted
## Where the guide card may stand, read from the HUD (ADR 0048 section 1): the dock and the folded
## tab's slot, stood again only when what they are built from changed, and the placement and carry
## buttons' rects the card keeps clear of. Split out of `CoachMark`; it reads no node of its own,
## only the HUD root and the director it is handed, and changes nothing of the mark's: `refresh`
## and `read_placement` return what changed and `CoachMark` does the rest.

const PILL_STEP_DP: float = 8.0  ## The pill width is read in steps of this.
const FIND_EVERY: int = GuideLookup.FIND_EVERY

## `GuideDock.place` for the layout in force (empty: no room).
var dock: Rect2 = Rect2()
## `GuideDock.tab_slot`: where the folded tab stands.
var tab_slot: Rect2 = Rect2()
## What the dock was built from, packed; -1 forces the first.
var dock_key: int = -1
var dock_band: Rect2 = Rect2()
var dock_rects: Dictionary[StringName, Rect2] = {}
## The last dock had room, and whether the last `refresh` that stood a dock flipped it.
var roomy_now: bool = true
var roomy_flipped: bool = false
## The placement buttons' node (the card keeps clear of it); found under the HUD when not set.
var ghost: Control = null  ## A `GhostControls`: anything with `button_rects(out)`.
## The Board, Unload and Mine buttons' node, kept clear of the same way; found when not set.
var carry: Control = null  ## A `CarryControls`: anything with `button_rects(out)`.
var avoid: Array[Rect2] = []  ## The placement buttons that show now.
var group_column: GroupColumn = null
var build_button: BuildButton = null
var economy_pill: EconomyPill = null

var _shown: HudCorners.Shown = HudCorners.Shown.new()  ## Reused: filled from `HudState` each look.
var _next_hud: int = 0
var _next_ghost: int = 0
var _avoid_seen: Array[Rect2] = []  ## What the last layout was made for.


## The dock and the folded tab's slot, again when what they are built from changed: the screen (a
## resize or turn clears `dock_key`), the unfolds of `HudState` (drawer,
## full map, the command bar's slot, width and height: what its `changed` signal reports, read
## here as the key so a change the signal does not name is seen too), the group column's count,
## the strike button, the aim, the Ready chip, the pill's width, the safe rect's size and an ad
## band. A pure function of `GuideDock`, so nothing is searched. Returns whether it stood them
## again; then `roomy_flipped` says whether the dock's having room changed. `hud` and `aim` may be
## null (no HUD state, no strike); the card's size caps are `max_width_dp` and `max_height_pct`.
## `ad_band` is a Callable returning the band's Rect2. The guide card and the mission card share it.
func refresh(
	hud_root: Node,
	hud: HudState,
	aim: StrikeAim,
	safe_rect: Rect2,
	dp: float,
	mirror: bool,
	max_width_dp: float,
	max_height_pct: float,
	ad_band: Callable
) -> bool:
	_find_hud(hud_root)
	var shown: HudCorners.Shown = _shown
	shown.drawer = false
	shown.map = false
	shown.card = false
	shown.bar = false
	shown.bar_width = 0.0
	shown.bar_tall = true
	shown.bar_rows = 2
	if hud != null:
		hud.fill(shown)
		hud.fill_bar(shown)
	var portrait: bool = HudLayout.is_portrait()
	var groups: int = group_column.item_count() if is_instance_valid(group_column) else 1
	var ready: bool = is_instance_valid(build_button) and build_button.ready_type >= 0
	var pill: int = (
		ceili(economy_pill.size.x / dp / PILL_STEP_DP) if is_instance_valid(economy_pill) else 0
	)
	var band: Rect2 = ad_band.call()
	var flags: int = (
		int(portrait)
		| int(shown.map) << 1
		| int(shown.drawer) << 2
		| int(aim != null and aim.owned) << 3
		| int(aim != null and aim.active) << 4
		| int(ready) << 5
		| int(shown.bar) << 6
		| int(shown.bar_tall) << 7
	)
	var key: int = (
		flags
		| groups << 8
		| roundi(shown.bar_width) << 16
		| int(mirror) << 30
		| int(shown.bar_rows > 2) << 31  # A third order row (P299).
		| pill << 32
	)
	key |= (roundi(safe_rect.size.x) & 0xFFF) << 40 | (roundi(safe_rect.size.y) & 0xFFF) << 52
	if key == dock_key and band == dock_band:
		return false
	dock_key = key
	dock_band = band
	var dock_shown: HudCorners.Shown = GuideDock.shown_for_dock(
		portrait,
		shown.map,
		shown.drawer,
		groups,
		aim != null and aim.owned,
		ready,
		aim != null and aim.active,
		shown.bar,
		shown.bar_tall,
		shown.bar_rows
	)
	dock_shown.bar_width = shown.bar_width
	dock_shown.pill_width = pill * PILL_STEP_DP
	var rects: Dictionary[StringName, Rect2] = GuideDock.hud_for_dock(
		safe_rect, portrait, dp, mirror, dock_shown
	)
	if band.has_area():
		rects[GuideDock.AD_BAND] = band
	dock_rects = rects
	var values: Dictionary[StringName, float] = {
		GuideDock.MAX_WIDTH_KEY: max_width_dp,
		GuideDock.MAX_HEIGHT_KEY: max_height_pct,
	}
	dock = GuideDock.place(safe_rect, portrait, dp, mirror, rects, values)
	tab_slot = GuideDock.tab_slot(safe_rect, dp, mirror, rects)
	var roomy: bool = GuideDock.has_room(dock, dp)
	roomy_flipped = roomy != roomy_now
	roomy_now = roomy
	return true


## Looks for the HUD parts the dock reads (the group column, BUILD, the pill) while one is missing,
## every `FIND_EVERY` frames.
func _find_hud(hud_root: Node) -> void:
	if hud_root == null:
		return
	if (
		is_instance_valid(group_column)
		and is_instance_valid(build_button)
		and is_instance_valid(economy_pill)
	):
		return
	var frame: int = Engine.get_process_frames()
	if frame < _next_hud:
		return
	_next_hud = frame + FIND_EVERY
	group_column = _first(hud_root, GroupColumn) as GroupColumn
	build_button = _first(hud_root, BuildButton) as BuildButton
	economy_pill = _first(hud_root, EconomyPill) as EconomyPill


## The placement and carry buttons' rects now. Returns whether they changed, which lays the card
## out again (the card folds or moves off them, and Skip is judged anew).
func read_placement(hud_root: Node) -> bool:
	if (not is_instance_valid(ghost) or not is_instance_valid(carry)) and hud_root != null:
		var frame: int = Engine.get_process_frames()
		if frame >= _next_ghost:
			_next_ghost = frame + FIND_EVERY
			if not is_instance_valid(ghost):
				ghost = _first(hud_root, GhostControls) as Control
			if not is_instance_valid(carry):
				carry = _first(hud_root, CarryControls) as Control
	avoid.clear()
	for buttons: Variant in [ghost, carry]:  # Untyped: a freed node must not be cast.
		if is_instance_valid(buttons):
			(buttons as Object).call(&"button_rects", avoid)
	if avoid != _avoid_seen:
		_avoid_seen.assign(avoid)
		return true
	return false


func _first(hud_root: Node, type: Script) -> Node:
	for node: Node in hud_root.find_children("*", type.get_global_name(), true, false):
		return node
	return null
