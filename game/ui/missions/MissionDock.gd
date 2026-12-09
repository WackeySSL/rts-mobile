class_name MissionDock
extends RefCounted
## Where the mission's objective card stands (ADR 0056 section 14, plan row P710a): the tutorial
## card's dock (`GuideDock.place`, ADR 0048 section 1) and its folded tab's slot, from the same HUD
## facts the guide card reads, through the same `GuideHudDock`. A mission has no tutorial, so the
## two never stand at once; a mission has no ad band and no placement buttons to keep clear of.
## `refresh` stands them again only when those facts or the screen changed (a packed key), so
## nothing is searched per frame but the HUD parts while one is still missing.

var hud: HudState
var strike_aim: StrikeAim
var hud_root: Node
var mirror: bool = false
var settings: MissionHudSettingsDef
## The dock and the tab's slot as last stood, base px (empty: none); `roomy` the dock's room.
var dock: Rect2:
	get:
		return _hud.dock
var tab_slot: Rect2:
	get:
		return _hud.tab_slot
var roomy: bool:
	get:
		return _hud.roomy_now

var _hud: GuideHudDock = GuideHudDock.new()


## Forgets the last key: the next `refresh` stands the dock again (a resize or a turn).
func stale() -> void:
	_hud.dock_key = -1


## Stands the dock again when the HUD or the screen changed; returns whether it did.
func refresh(safe: Rect2, dp: float) -> bool:
	var tall: float = float(settings.card_max_height_pct)
	return _hud.refresh(
		hud_root, hud, strike_aim, safe, dp, mirror, settings.card_max_width_dp, tall, _no_band
	)


func _no_band() -> Rect2:
	return Rect2()
