extends GdUnitTestSuite
## The command bar's look (plan row P610, STYLE.md "Treadline UI look"): every key and order button
## wears the `OrderButton` plate, Mend has its own glyph (`glyph_mend`) and Repair keeps
## `glyph_repair`, the words are at least 14 sp, and each word reads on its plate at 4.5:1 or more
## (at rest, pressed, hover, dimmed, lit and the armed Sell's amber). Geometry is pinned by
## test_command_bar_stack.gd, which this row leaves unchanged.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const THEME: String = "res://game/ui/theme.tres"
const MIN_CONTRAST: float = 4.5
const MIN_WORD_SP: int = 14

var _main: Node2D
var _window_size_before: Vector2i
var _bar: CommandBar


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()


## At the six sizes of ScreenSizes.ALL (landscape and portrait): every key and order button wears
## the plate and an Order word, and Mend and Repair have their own glyphs.
func test_every_button_wears_the_plate_and_mend_has_its_own_glyph_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var buttons: Array[Button] = [_bar.find_child("Deselect", true, false) as Button]
		for order: Dictionary in CommandBar.ORDERS:
			buttons.append(_bar.order_button(order["id"]))
		for button: Button in buttons:
			var why: String = "%s %s" % [size, button.name]
			assert_str(String(button.theme_type_variation)).override_failure_message(why).is_equal(
				"OrderButton"
			)
			var word: Label = button.get_node("Face/Word")
			(
				assert_array(["OrderWord", "OrderWordDim", "OrderWordOn", "OrderWordWarn"])
				. override_failure_message(why)
				. contains([String(word.theme_type_variation)])
			)
		var mend: Texture2D = (
			(_bar.order_button(&"mend").get_node("Face/Glyph") as TextureRect).texture
		)
		var repair: Texture2D = (
			(_bar.order_button(&"repair").get_node("Face/Glyph") as TextureRect).texture
		)
		assert_str(mend.resource_path).ends_with("icons/glyph_mend.svg")
		assert_str(repair.resource_path).ends_with("icons/glyph_repair.svg")


## One design for the whole bar (P299, Michael 2026-12-14: "de skal være ens i design højde"):
## the selection chips and "+N" wear the order buttons' plate at rest (`OrderChip`, the very
## stylebox of `OrderButton`'s normal state) and stand exactly as high as the order buttons, on
## the same bottom line as Clear, at the six sizes, with a unit type, a building and a carrier (its
## seat pips under the count).
func test_the_chips_share_the_order_plate_and_height_at_the_six_sizes() -> void:
	var theme: Theme = load(THEME) as Theme
	assert_object(theme.get_stylebox(&"panel", &"OrderChip")).is_same(
		theme.get_stylebox(&"normal", &"OrderButton")
	)
	assert_float(CommandBar.CHIP_H_DP).is_equal(CommandBar.ORDER_DP.y)
	for size: Vector2i in ScreenSizes.ALL:
		await _open(size)
		var clear: Control = _bar.find_child("Deselect", true, false) as Control
		var controller: PlayerController = _main.get_node("PlayerController")
		for ids: Array in [[1], [2], [3]]:  # The tank, the Turbine Hall, the carrier (seat pips).
			controller.selection.set_ids(PackedInt32Array(ids))
			for _frame: int in 3:
				await await_idle_frame()
			var why: String = "%s %s" % [size, ids]
			var chip: Control = _bar.find_child("Chip", true, false) as Control
			assert_bool(chip.is_visible_in_tree()).override_failure_message(why).is_true()
			assert_str(String(chip.theme_type_variation)).override_failure_message(why).is_equal(
				"OrderChip"
			)
			var rect: Rect2 = chip.get_global_rect()
			var key: Rect2 = clear.get_global_rect()
			var where: String = "%s: chip %s, Clear %s" % [why, rect, key]
			assert_float(rect.size.y).override_failure_message(where).is_equal_approx(
				key.size.y, 1.0
			)
			assert_float(rect.end.y).override_failure_message(where).is_equal_approx(key.end.y, 1.0)
		var more: Control = _bar.find_child("More", true, false) as Control
		assert_str(String(more.theme_type_variation)).is_equal("OrderChip")


## The words are at least 14 sp in the theme file itself (a fresh copy: the running theme's sizes
## are scaled by dp, so they could not fail this).
func test_the_words_are_at_least_14_sp_in_the_theme_file() -> void:
	var theme: Theme = ResourceLoader.load(THEME, "", ResourceLoader.CACHE_MODE_IGNORE)
	for variation: StringName in [&"OrderWord", &"OrderWordDim", &"OrderWordOn", &"OrderWordWarn"]:
		assert_int(theme.get_font_size(&"font_size", variation)).is_greater_equal(MIN_WORD_SP)


func test_each_word_reads_on_its_plate() -> void:
	var theme: Theme = load(THEME)
	var pairs: Dictionary[String, Array] = {
		"word at rest": [&"OrderWord", &"OrderButton", &"normal"],
		"word hover": [&"OrderWord", &"OrderButton", &"hover"],
		"word pressed": [&"OrderWord", &"OrderButton", &"pressed"],
		"dim word": [&"OrderWordDim", &"OrderButton", &"disabled"],
		"lit word": [&"OrderWordOn", &"OrderLit", &"normal"],
		"armed Sell": [&"OrderWordWarn", &"OrderButton", &"normal"],
		"armed Sell hover": [&"OrderWordWarn", &"OrderButton", &"hover"],
		"armed Sell pressed": [&"OrderWordWarn", &"OrderButton", &"pressed"],
		"lit word disabled": [&"OrderWordOn", &"OrderLit", &"disabled"],
	}
	for why: String in pairs:
		var pair: Array = pairs[why]
		var word: Color = theme.get_color(&"font_color", pair[0])
		var plate: StyleBoxFlat = theme.get_stylebox(pair[2], pair[1]) as StyleBoxFlat
		assert_object(plate).override_failure_message(why).is_not_null()
		var ratio: float = _contrast(word, plate.bg_color)
		assert_float(ratio).override_failure_message("%s: %.2f:1" % [why, ratio]).is_greater_equal(
			MIN_CONTRAST
		)


## The lit plate is more than a colour: a thick edge and a different fill (not colour alone); the
## unlit plates keep a 1 px edge.
func test_the_lit_plate_has_a_thick_edge_and_the_rest_a_thin_one() -> void:
	var theme: Theme = load(THEME)
	var lit: StyleBoxFlat = theme.get_stylebox(&"normal", &"OrderLit") as StyleBoxFlat
	var rest: StyleBoxFlat = theme.get_stylebox(&"normal", &"OrderButton") as StyleBoxFlat
	assert_int(lit.border_width_left).is_greater_equal(3)
	assert_int(rest.border_width_left).is_equal(1)
	assert_bool(lit.bg_color.is_equal_approx(rest.bg_color)).is_false()


func _open(size: Vector2i) -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
	get_window().size = size
	await await_idle_frame()
	_main = auto_free((load("res://scenes/main.tscn") as PackedScene).instantiate())
	var runner: MatchRunner = _main.get_node("MatchRunner")
	runner.scenario = (
		Rig
		. scenario(
			(
				[
					Rig.spawn(1, "light_tank", 15, 14),
					Rig.spawn(1, "power_plant", 9, 9),
					Rig.spawn(1, "fossil_bunk_wagon", 17, 14),
				]
				as Array[SpawnDef]
			)
		)
	)
	runner.paused = true
	add_child(_main)
	await await_idle_frame()
	_bar = _main.get_node("Hud").find_child("CommandBar", true, false) as CommandBar


func _luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4)


func _contrast(a: Color, b: Color) -> float:
	var one: float = _luminance(a)
	var other: float = _luminance(b)
	return (maxf(one, other) + 0.05) / (minf(one, other) + 0.05)
