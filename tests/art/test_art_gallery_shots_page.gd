extends GdUnitTestSuite
## The Shots page of the art gallery (plan row P889, STYLE.md "Combat effects"): one row for each
## piece of the finished shot set, built from the match's own planners and `LifeSettings`, on grass
## and on sand at the three camera zooms. Pixels cannot be read headless, so the tests read the
## page's nodes: which rows, which stages, which stage has a coded item. The planners themselves
## are pinned in test_projectile_exhaust.gd, test_shell_streak.gd, test_projectile_trail.gd,
## test_bomb_fall.gd and test_effects_layer_flashes.gd.

const Gallery: GDScript = preload("res://game/view/art_gallery.gd")
const Shots: GDScript = preload("res://game/view/art_gallery_shots.gd")
const GALLERY_PATH: String = "res://scenes/dev/art_gallery.tscn"
const SOURCE_PATH: String = "res://game/view/art_gallery_shots.gd"
const SHOTS_PAGE: int = 8
const ROWS: Array[String] = [
	"Spacer",
	"RowBodyBreakerMissile",
	"RowBodyWildcatterRocket",
	"RowBodyBomb",
	"RowMissileBreakerMissile",
	"RowMissileWildcatterRocket",
	"RowShells",
	"RowTracer",
	"RowBomb",
	"RowMuzzle",
	"RowImpact",
]
## The rows whose stages carry an FxUber item for the shader's quads (exhaust, streak, flashes).
const CODED: Array[String] = [
	"RowMissileBreakerMissile", "RowMissileWildcatterRocket", "RowShells", "RowMuzzle", "RowImpact"
]
const ZOOM_GROUPS: Dictionary[String, float] = {"Z075": 0.75, "Z100": 1.0, "Z150": 1.5}


func before_test() -> void:
	_assert_quit_on_go_back_restored()


func after() -> void:
	_assert_quit_on_go_back_restored()


func test_the_shots_page_is_the_last_of_nine_and_is_built_when_first_shown() -> void:
	assert_int(Gallery.PAGES.size()).is_equal(9)
	assert_str(Gallery.PAGES[SHOTS_PAGE]).is_equal("Shots")
	var gallery: Control = await _open_gallery()
	var page: Control = gallery.get_node("ShotsPage")
	assert_bool(page.visible).is_false()
	assert_int(page.get_child_count()).is_equal(0)
	_turn_to(gallery, SHOTS_PAGE)
	assert_str((gallery.get_node("%PageButton") as Button).text).is_equal("Shots")
	assert_bool(page.visible).is_true()
	assert_array(page.get_children().map(_node_name)).is_equal(["Scroll"])
	_turn_to(gallery, 1)
	assert_str((gallery.get_node("%PageButton") as Button).text).is_equal("Units")
	assert_bool(page.visible).is_false()


func test_the_rows_are_the_bodies_the_missiles_the_shells_the_tracer_the_bomb_and_the_flashes(
) -> void:
	var gallery: Control = await _open_gallery()
	_turn_to(gallery, SHOTS_PAGE)
	var rows: Node = gallery.get_node("ShotsPage/Scroll/Rows")
	assert_array(rows.get_children().map(_node_name)).is_equal(ROWS)
	for row: Node in rows.get_children():
		assert_array(row.get_children().map(_node_name)).is_equal(["Grass", "Sand"])
		assert_that((row.get_node("Grass") as ColorRect).color).is_equal(
			Gallery.TERRAIN_COLORS[&"grass_b"]
		)
		assert_that((row.get_node("Sand") as ColorRect).color).is_equal(
			Gallery.TERRAIN_COLORS[&"sand"]
		)


func test_each_ground_has_a_stage_at_each_zoom_and_the_coded_rows_an_uber_item() -> void:
	var gallery: Control = await _open_gallery()
	_turn_to(gallery, SHOTS_PAGE)
	var rows: Node = gallery.get_node("ShotsPage/Scroll/Rows")
	for row: Node in rows.get_children():
		if row.name == &"Spacer":
			continue
		var coded: bool = CODED.has(String(row.name))
		for ground: String in ["Grass", "Sand"]:
			var half: Node = row.get_node(ground)
			var stages: Array[Node] = half.get_children().filter(
				func(node: Node) -> bool: return node is Node2D
			)
			assert_array(stages.map(_node_name)).is_equal(ZOOM_GROUPS.keys())
			for stage: Node in stages:
				var zoom: float = ZOOM_GROUPS[String(stage.name)]
				assert_vector((stage as Node2D).scale).is_equal(Vector2(zoom, zoom))
				assert_bool(stage.has_node("FxUber")).is_equal(coded)
				if coded:
					assert_bool((stage.get_node("FxUber") as FxUber).painter.is_valid()).is_true()
			assert_float((half as Control).custom_minimum_size.x).is_greater_equal(
				Shots.MIN_HALF_PX
			)


func test_the_page_draws_with_the_matchs_own_planners_and_data_never_art_of_its_own() -> void:
	var source: String = FileAccess.get_file_as_string(SOURCE_PATH)
	assert_bool(source.contains("assets/art")).is_false()
	for planner: String in [
		"ProjectileExhaust",
		"ProjectileTrail",
		"ShellStreak",
		"BombFall",
		"FlashPlan",
		"LifeSettings"
	]:
		assert_bool(source.contains(planner)).override_failure_message(planner).is_true()


func _turn_to(gallery: Control, steps: int) -> void:
	for step: int in steps:
		gallery.get_node("%PageButton").pressed.emit()


func _node_name(node: Node) -> String:
	return String(node.name)


func _assert_quit_on_go_back_restored() -> void:
	var restored: bool = get_tree().quit_on_go_back
	assert_bool(restored).override_failure_message("quit_on_go_back leaked").is_false()


func _open_gallery() -> Control:
	var gallery: Control = auto_free((load(GALLERY_PATH) as PackedScene).instantiate())
	var parent: Control = auto_free(Control.new())
	parent.size = Vector2(1280, 720)
	add_child(parent)
	parent.add_child(gallery)
	await await_idle_frame()
	return gallery
