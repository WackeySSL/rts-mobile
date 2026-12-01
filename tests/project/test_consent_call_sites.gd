extends GdUnitTestSuite
## ADS1a: who may ask for consent. `ensure_consent` is named only by AdService (its definition),
## IntroPlayer (the first try) and MenuRoot (the retry, the one place that passes `true`). Nothing
## else, the battle screen included, may call it, build a Callable to it from a string or reach it
## by another route. A new caller fails here and has to be argued for.

const ROOTS: Array[String] = ["res://game", "res://scenes"]
const ALLOWED: Array[String] = [
	"res://game/ads/AdService.gd",
	"res://game/view/intro/IntroPlayer.gd",
	"res://game/ui/menu/MenuRoot.gd",
]
const RETRY: String = 'Callable(ads, "ensure_consent").bind(true)'
## Any spelling of the name or of the retry's switch outside the allowed files.
const NAME_PATTERN: String = "ensure_consent|only_if_due"


func test_only_the_service_the_intro_and_the_menu_root_name_ensure_consent() -> void:
	var pattern: RegEx = RegEx.create_from_string(NAME_PATTERN)
	var found: Array[String] = []
	for root: String in ROOTS:
		for path: String in _files(root):
			if pattern.search(FileAccess.get_file_as_string(path)) != null:
				found.append(path)
	found.sort()
	var want: Array[String] = ALLOWED.duplicate()
	want.sort()
	assert_array(found).is_equal(want)


func test_the_retry_flag_is_passed_only_by_the_menu_root() -> void:
	assert_str(FileAccess.get_file_as_string("res://game/ui/menu/MenuRoot.gd")).contains(RETRY)
	var intro: String = FileAccess.get_file_as_string("res://game/view/intro/IntroPlayer.gd")
	assert_str(intro).contains('Callable(ads, "ensure_consent")\n')
	assert_bool(intro.contains("only_if_due")).is_false()


func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd") or file.ends_with(".tscn"):
			out.append(dir.path_join(file))
	return out
