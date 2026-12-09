class_name MoreLevel
extends MenuLevel
## The MORE level (plan row NS10): RANK (with the commander's title), HOW TO PLAY, SETTINGS and
## CREDITS & LICENCES.

const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")

## Tests inject this before the screen is pushed; null means the Progression autoload.
var progression: ProgressionScript = null

var _rank: MenuRowButton


func level_title() -> String:
	MainMenuText.register()
	return tr(MainMenuText.MORE)


func make_items() -> Array[MenuRowButton]:
	progression = progression if progression != null else (Progression as ProgressionScript)
	_rank = MenuRowButton.make("", MenuRoutes.RANK)
	return [
		_rank,
		MenuRowButton.make(tr(MainMenuText.HOW_TO_PLAY), MenuRoutes.HOW_TO_PLAY),
		MenuRowButton.make(tr(MainMenuText.SETTINGS), MenuRoutes.SETTINGS),
		MenuRowButton.make(tr(MainMenuText.CREDITS), MenuRoutes.LICENCES),
	]


func refresh_items() -> void:
	var title: String = progression.title(progression.rank()).to_upper()
	_rank.word = tr(MainMenuText.RANK_HINT) % title
	_rank.text = _rank.word
