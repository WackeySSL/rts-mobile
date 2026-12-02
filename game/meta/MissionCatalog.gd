class_name MissionCatalog
extends Resource
## The mission chapters in order, one per side (ADR 0056 section 1). The instance is
## `res://data/missions/catalog.tres`; the content rows append the missions. Unlock order is the
## order of a chapter's list. Meta only, never sim.

const DEFAULT_PATH: String = "res://data/missions/catalog.tres"

@export var chapters: Array[MissionChapterDef] = []


## The shipped catalog, or null when the file is missing.
static func load_default() -> MissionCatalog:
	return load(DEFAULT_PATH) as MissionCatalog


## The mission with `id`, or null.
func find(id: StringName) -> MissionDef:
	for chapter: MissionChapterDef in chapters:
		for mission: MissionDef in chapter.missions:
			if mission.id == id:
				return mission
	return null


## The chapter with `number`, or null.
func chapter(number: int) -> MissionChapterDef:
	for entry: MissionChapterDef in chapters:
		if entry.number == number:
			return entry
	return null


## The chapter of `side`, or null.
func chapter_for_side(side: StringName) -> MissionChapterDef:
	for entry: MissionChapterDef in chapters:
		if entry.side == side:
			return entry
	return null


## The mission before `id` in its chapter; null for a chapter's first or an unknown id.
func previous(id: StringName) -> MissionDef:
	return _neighbour(id, -1)


## The mission after `id` in its chapter; null for a chapter's last or an unknown id.
func next(id: StringName) -> MissionDef:
	return _neighbour(id, 1)


func mission_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: MissionChapterDef in chapters:
		for mission: MissionDef in entry.missions:
			ids.append(mission.id)
	return ids


## "" when the catalog is sound, else the first problem found: chapters numbered 1, 2, ... in
## order, one per side, each mission in place with the id `c<chapter>m<place>` (so ids are unique
## and save-safe), its chapter's side and a par time not below 0.
func problem() -> String:
	if chapters.is_empty():
		return "no chapters"
	var sides: Dictionary[StringName, bool] = {}
	for index: int in chapters.size():
		var entry: MissionChapterDef = chapters[index]
		if entry == null:
			return "a null chapter"
		if entry.number != index + 1:
			return "chapter %d: numbers must run 1, 2, ... in order" % (index + 1)
		if not MissionDef.SIDES.has(entry.side) or sides.has(entry.side):
			return "chapter %d: unknown side or a second chapter for it" % entry.number
		sides[entry.side] = true
		var found: String = _planned_problem(entry)
		if found == "":
			found = _missions_problem(entry)
		if found != "":
			return "chapter %d: %s" % [entry.number, found]
	return ""


## A chapter lists at most the missions it plans (`planned` 0: no plan).
static func _planned_problem(entry: MissionChapterDef) -> String:
	if entry.planned < 0 or (entry.planned > 0 and entry.missions.size() > entry.planned):
		return "more missions than planned (%d)" % entry.planned
	return ""


func _missions_problem(entry: MissionChapterDef) -> String:
	for index: int in entry.missions.size():
		var mission: MissionDef = entry.missions[index]
		if mission == null:
			return "a null mission"
		if mission.chapter != entry.number or mission.place != index + 1:
			return "%s: chapter or place out of order" % mission.id
		if mission.id != MissionDef.id_for(entry.number, index + 1):
			return (
				"%s: the id must be %s" % [mission.id, MissionDef.id_for(entry.number, index + 1)]
			)
		if mission.side != entry.side:
			return "%s: side differs from the chapter's" % mission.id
		if mission.par_ticks < 0:
			return "%s: par_ticks below 0" % mission.id
	return ""


func _neighbour(id: StringName, step: int) -> MissionDef:
	for entry: MissionChapterDef in chapters:
		for index: int in entry.missions.size():
			if entry.missions[index].id != id:
				continue
			var other: int = index + step
			return entry.missions[other] if other >= 0 and other < entry.missions.size() else null
	return null
