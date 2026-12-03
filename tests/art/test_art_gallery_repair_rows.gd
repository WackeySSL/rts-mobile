extends GdUnitTestSuite
## The repair rows of the gallery's Life page (plan P281): one live row per look, a
## `RepairStage` at the zooms 0.75 and 1.0 on grass and on sand, after the rows of the kinds,
## inside their halves at the three base sizes of the gallery and as wide as the other rows (no
## sideways scroll at 1280).

const GALLERY_PATH: String = "res://scenes/dev/art_gallery.tscn"
const LIFE_PAGE: int = 7
const BASES: Array[Vector2] = [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 960)]
const LOOKS: Dictionary[String, StringName] = {
	"Weld": &"weld", "Drone": &"drone", "GlowWarm": &"glow_warm", "GlowMint": &"glow_mint"
}
const ZOOMS: Dictionary[String, float] = {"Z075": 0.75, "Z100": 1.0}


func before_test() -> void:
	assert_bool(get_tree().quit_on_go_back).is_false()


func test_each_look_is_a_row_with_a_stage_per_zoom_on_each_ground() -> void:
	var gallery: Control = await _open_gallery(BASES[0])
	_turn_to(gallery)
	for row_name: String in LOOKS:
		var row: Node = gallery.get_node("LifePage/Scroll/Rows/RowRepair" + row_name)
		assert_int(row.get_child_count()).is_equal(2)
		for ground: String in ["Grass", "Sand"]:
			var half: Node = row.get_node(ground)
			assert_bool(half.has_node("Label")).is_equal(ground == "Grass")
			for group: String in ZOOMS:
				var stage: RepairStage = half.get_node(group) as RepairStage
				assert_object(stage).is_not_null()
				assert_that(stage.look).is_equal(LOOKS[row_name])
				assert_vector(stage.scale).is_equal(Vector2.ONE * ZOOMS[group])
	gallery.get_parent().free()


func test_the_repair_rows_follow_the_kinds_and_keep_to_the_width_of_the_page() -> void:
	for base: Vector2 in BASES:
		var gallery: Control = await _open_gallery(base)
		_turn_to(gallery)
		await await_idle_frame()
		var rows: Node = gallery.get_node("LifePage/Scroll/Rows")
		var names: Array[String] = []
		for row: Node in rows.get_children():
			names.append(String(row.name))
		assert_int(names.find("RowRepairWeld")).is_equal(names.size() - 4)
		assert_str(names[names.size() - 6]).is_equal("RowLaunchRing")
		assert_str(names[names.size() - 5]).is_equal("RepairGap")
		var scroll: ScrollContainer = gallery.get_node("LifePage/Scroll")
		assert_float(scroll.get_h_scroll_bar().max_value).is_less_equal(
			scroll.get_h_scroll_bar().page
		)
		for look: String in LOOKS:
			for ground: String in ["Grass", "Sand"]:
				var half: Control = rows.get_node("RowRepair%s/%s" % [look, ground])
				var box: Rect2 = half.get_global_rect()
				for stage: Node in half.find_children("*", "RepairStage", false, false):
					var at: Vector2 = (stage as RepairStage).global_position
					(
						assert_bool(box.has_point(at))
						. override_failure_message(str(stage.get_path()))
						. is_true()
					)
		gallery.get_parent().free()


func _turn_to(gallery: Control) -> void:
	for step: int in LIFE_PAGE:
		gallery.get_node("%PageButton").pressed.emit()


func _open_gallery(base_size: Vector2) -> Control:
	var gallery: Control = auto_free((load(GALLERY_PATH) as PackedScene).instantiate())
	var parent: Control = auto_free(Control.new())
	parent.size = base_size
	add_child(parent)
	parent.add_child(gallery)
	await await_idle_frame()
	return gallery
