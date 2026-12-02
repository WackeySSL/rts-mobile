class_name MissionChapterDef
extends Resource
## One chapter of the missions (ADR 0056 sections 1 and 19): its number, its side and its missions
## in play order. The title and hook are words-table keys. Meta only, never sim.

@export var number: int = 1
## The faction id of the chapter (`MissionDef.SIDES`).
@export var side: StringName = &"fossil"
@export var missions: Array[MissionDef] = []
## How many missions the chapter will have (P714: the catalog grows a row at a time); its trophy
## needs that many listed and won. 0: as many as are listed.
@export var planned: int = 0


func title_key() -> String:
	return "mission.chapter.%d.title" % number


func hook_key() -> String:
	return "mission.chapter.%d.hook" % number
