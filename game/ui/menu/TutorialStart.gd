class_name TutorialStart
extends RefCounted
## What the tutorial screen and the match host share (plan row P544, ADR 0044 sections 1 and 2): the
## lessons in teaching order and a lesson's `MatchSetup` built from its lesson file alone. A lesson
## is a match of its own (never written to the resume file, ADR 0042 section 6), so leaving one and
## coming back starts it again from the top. An older save may still hold the key `offered` in
## section `tutorial` (the first-launch offer, gone since row 275); nothing reads it.

## The order the screen lists them.
const ORDER: Array[StringName] = [&"basics", &"strikes", &"air", &"support"]
const LESSON_PATH: String = "res://data/tutorial/%s.tres"
## The route a lesson's end, and Leave tutorial, return to (`MenuFlow.take_pending_screen`).
const RETURN_SCREEN: StringName = MenuRoutes.TUTORIAL


## The lesson `id` from its file, or null when there is none.
static func lesson(id: StringName) -> TutorialLessonDef:
	var path: String = LESSON_PATH % id
	return load(path) as TutorialLessonDef if ResourceLoader.exists(path) else null


## The setup of `def`: its scenario, seed and scripted enemy at seat 2, no level and no map id.
## Null when the lesson names no scenario or no enemy.
static func setup_for(def: TutorialLessonDef) -> MatchSetup:
	if def == null or def.scenario == null or def.enemy == null:
		return null
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = def.scenario.resource_path
	setup.match_seed = def.match_seed
	setup.opponents.append(def.enemy)
	setup.lesson_id = def.id
	return setup


## Where a finished lesson `id` leads: after Basics, while no skirmish was ever completed, the
## "play your first match" step (`TutorialNext`); the lesson list otherwise. Stateless on purpose:
## a Basics replay before any match offers the step again, one after a first match does not.
static func finish_screen(id: StringName) -> StringName:
	var ads: Dictionary = SaveService.get_section(&"ads")
	if id == ORDER[0] and int(ads.get("completed_matches", 0)) == 0:
		return MenuRoutes.TUTORIAL_NEXT
	return RETURN_SCREEN


## The first skirmish the step offers: the first map of the catalog (the skirmish menu's first
## pick), the Fossil side against Renew at Easy, built by the map select's own `make_setup`.
## `map_seed` is drawn by the caller (the flow's `seed_source`). Null when the data is unusable.
static func first_match_setup(map_seed: int) -> MatchSetup:
	var maps: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	if maps == null or maps.map_ids().is_empty():
		return null
	var map: StringName = maps.map_ids()[0]
	var size: int = MapSelect.tiles_of(map, maps.default_size)
	var spec: MapSpec = MapSelect.usable_spec(
		maps, map, MapSelect.FOSSIL, map_seed & MapCode.SEED_MAX, size
	)
	return MapSelect.make_setup(maps, map, MapSelect.FOSSIL, &"easy", spec)


## Starts lesson `id` through `flow` (MenuFlow). Always `await` it.
static func start(flow: Node, id: StringName) -> Error:
	var setup: MatchSetup = setup_for(lesson(id))
	if setup == null:
		push_warning("TutorialStart: lesson %s has no scenario or enemy" % id)
		return ERR_FILE_NOT_FOUND
	return await flow.call(&"start_match", setup) as Error


## The first lesson that is not done, or &"" when all are.
static func next_lesson() -> StringName:
	for id: StringName in ORDER:
		if not TutorialDirector.is_done(id):
			return id
	return &""
