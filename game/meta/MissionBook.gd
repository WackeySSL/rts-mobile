class_name MissionBook
extends RefCounted
## The missions' side of `Progression` (ADR 0056 section 13): the catalog, the saved progress, the
## unlock order and the side the Missions screen opens on. `Progression.missions` holds it; the
## award itself stays in `Progression.award_match`. Every call reads the save, nothing is cached.
## Meta only, never sim.

const SaveServiceScript: GDScript = preload("res://game/meta/save_service.gd")

## The shipped missions, or null when the catalog was unusable (then no mission is open).
var catalog: MissionCatalog = null

var _save: SaveServiceScript = null
var _report: Callable = Callable()


func _init(save: SaveServiceScript, missions: MissionCatalog, report: Callable) -> void:
	_save = save
	catalog = missions
	_report = report


## The saved progress, read now.
func progress() -> MissionProgress:
	return MissionProgress.read(_save.get_section(MissionProgress.SECTION), _report)


## The best stars of a mission, 0-3 (0: not won).
func stars(mission_id: StringName) -> int:
	return progress().stars_of(mission_id)


## The fastest win in ticks; 0 when not won.
func best_ticks(mission_id: StringName) -> int:
	return progress().best_ticks_of(mission_id)


func is_won(mission_id: StringName) -> bool:
	return stars(mission_id) > 0


## A chapter's first mission is open from the start; each later one once the one before it in the
## same chapter is won. The chapters do not wait on each other. An unknown mission is never open.
func is_unlocked(mission_id: StringName) -> bool:
	if catalog == null or catalog.find(mission_id) == null:
		return false
	var before: MissionDef = catalog.previous(mission_id)
	return before == null or is_won(before.id)


## The side the Missions screen opens on (`MissionProgress.DEFAULT_SIDE` before any is saved).
func last_side() -> StringName:
	return progress().side()


## Saves the side the Missions screen opens on next time. False, with nothing changed, for an
## unknown side or a save that cannot take the write.
func set_last_side(side: StringName) -> bool:
	if not MissionDef.SIDES.has(side):
		return false
	if _save.is_read_only():
		_report.call("MissionBook: the save is read-only (newer version); no change made")
		return false
	var saved: MissionProgress = progress()
	saved.last_side = String(side)
	if _save.set_section(MissionProgress.SECTION, saved.to_section()):
		return true
	_report.call("MissionBook: the save refused section 'missions'; no change made")
	return false
