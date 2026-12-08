class_name PlayLevel
extends MenuLevel
## The PLAY level (plan row NS10): MISSIONS (only while a chapter has a mission), SKIRMISH and
## TUTORIAL, each with one muted line saying what it is.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")

## Tests inject this before the screen is pushed; null means the Progression autoload.
var progression: ProgressionScript = null

var _missions: MenuRowButton


func level_title() -> String:
	MainMenuText.register()
	return tr(MainMenuText.PLAY)


func make_items() -> Array[MenuRowButton]:
	progression = progression if progression != null else (Progression as ProgressionScript)
	var rows: Array[MenuRowButton] = []
	var book: MissionBook = progression.missions
	if book != null and book.catalog != null and not book.catalog.mission_ids().is_empty():
		_missions = MenuRowButton.make(tr(MainMenuText.MISSIONS), MenuRoutes.MISSIONS, " ")
		rows.append(_missions)
	rows.append(
		MenuRowButton.make(
			tr(MainMenuText.SKIRMISH), MenuRoutes.SKIRMISH, tr(MainMenuText.SKIRMISH_HINT)
		)
	)
	var lessons: String = tr(MainMenuText.TUTORIAL_HINT) % TutorialStart.ORDER.size()
	rows.append(MenuRowButton.make(tr(MainMenuText.TUTORIAL), MenuRoutes.TUTORIAL, lessons))
	return rows


func refresh_items() -> void:
	if _missions == null:
		return
	var book: MissionBook = progression.missions
	var ids: Array[StringName] = book.catalog.mission_ids()
	var done: int = ids.filter(book.is_won).size()
	_missions.set_hint(tr(MainMenuText.MISSIONS_HINT) % [done, ids.size()])
