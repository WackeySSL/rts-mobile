extends GdUnitTestSuite
## The look of the pause menu (plan P124b, Michael's design of 2026-11-05; rows since NS20, the
## NS5 mockup of 2026-12-07): the rows of buttons in the mockup's order and looks, the Vibration
## chip, the objective line, and the foot kept free, as the design draws it. The fit at every size
## is test_pause_menu's.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5
const FOOT_DP: float = 50.0 + 16.0  ## The foot kept free, as the design draws it.
const GLYPH_DP: float = 24.0

var _window_size_before: Vector2i
var _main: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


## The buttons stand in rows in the NS5 mockup's order (plan row NS20, Michael, 2026-12-07):
## Resume (the Developer menu beside it in a debug build), [How to play | Settings], [Restart |
## Surrender | Exit] and the chips [Vibration | Sound | Music]. Every row spans the column; Resume
## is the primary look with its glyph, the three-button row is 12 sp (`PauseRow`, Surrender
## `PauseRowDanger`) with no glyph, and How to play and Settings are `PausePair`.
func test_the_buttons_are_rows_in_order_with_their_looks() -> void:
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	await _open_menu()
	var top: Array[String] = ["ResumeButton"]
	if DevRoutes.is_enabled():
		top.append("DevMenuButton")
	var rows: Array = [
		top,
		["HelpButton", "SettingsButton"],
		["RestartButton", "SurrenderButton", "ExitButton"],
		["VibrationButton", "SoundButton", "MusicButton"],
	]
	var column: Control = _button("ResumeButton").get_parent().get_parent() as Control
	var column_rect: Rect2 = column.get_global_rect()
	var last_y: float = -1.0
	for row: Array in rows:
		var parent: Node = _button(row[0]).get_parent()
		var first: Rect2 = _button(row[0]).get_global_rect()
		var final: Rect2 = _button(row[-1]).get_global_rect()
		assert_float(first.position.x).is_equal_approx(column_rect.position.x, TOLERANCE_PX)
		assert_float(final.end.x).is_equal_approx(column_rect.end.x, TOLERANCE_PX)
		assert_float(first.position.y).override_failure_message(row[0]).is_greater(last_y)
		last_y = first.position.y
		var names: Array[String] = []
		for child: Node in parent.get_children():
			if child is Button:
				names.append(str(child.name))
		assert_array(names).is_equal(row)
	assert_object(_button("ResumeButton").icon).is_not_null()
	assert_int(_button("ResumeButton").get_theme_constant(&"icon_max_width")).is_greater_equal(
		roundi(UiScale.dp(GLYPH_DP))
	)
	for name: String in ["RestartButton", "SurrenderButton", "ExitButton"]:
		assert_object(_button(name).icon).override_failure_message(name).is_null()
	assert_str(_button("SurrenderButton").theme_type_variation).is_equal("PauseRowDanger")
	for name: String in ["RestartButton", "ExitButton"]:
		assert_str(_button(name).theme_type_variation).is_equal("PauseRow")
	for name: String in ["HelpButton", "SettingsButton"]:
		assert_str(_button(name).theme_type_variation).is_equal("PausePair")
	if DevRoutes.is_enabled():
		assert_str(_button("DevMenuButton").theme_type_variation).is_equal("PauseRow")
	# The row buttons and the chips are 12 sp (the mockup's: three across fit the floor).
	var twelve: int = roundi(UiScale.dp(12.0))
	for name: String in ["RestartButton", "SurrenderButton", "ExitButton", "VibrationButton"]:
		assert_int(_button(name).get_theme_font_size(&"font_size")).is_equal(twelve)


## The vibration chip is the accent's while on and muted while off (NS20: the same bare word), and
## its plate says it too: lighter with a 6 dp foot bar on, dark with a 2 dp bar off.
func test_the_vibration_chip_dims_when_off() -> void:
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	await _open_menu()
	var on_look: String = _button("VibrationButton").theme_type_variation
	assert_str(on_look).starts_with("PauseChip")
	assert_str(on_look).is_not_equal("PauseChipOff")
	# Not colour alone (Michael, 2026-12-08): on is the lighter plate with a 6 dp accent foot bar,
	# off the dark plate with a 2 dp bar; the word stays.
	var on_plate: StyleBoxFlat = _button("VibrationButton").get_theme_stylebox(&"normal")
	assert_int(on_plate.border_width_bottom).is_equal(roundi(UiScale.dp(6.0)))
	_button("VibrationButton").pressed.emit()
	assert_str(_button("VibrationButton").theme_type_variation).is_equal("PauseChipOff")
	assert_str(_button("VibrationButton").text).is_equal("VIBRATION")  # The bare word (NS20).
	var off_plate: StyleBoxFlat = _button("VibrationButton").get_theme_stylebox(&"normal")
	assert_int(off_plate.border_width_bottom).is_equal(roundi(UiScale.dp(2.0)))
	assert_float(off_plate.bg_color.get_luminance()).is_less(on_plate.bg_color.get_luminance())
	_button("VibrationButton").pressed.emit()
	assert_str(_button("VibrationButton").theme_type_variation).is_equal(on_look)


## A chip shows a finger on it (follow-up: chips had no pressed look): the theme's `pressed` and
## `hover_pressed` boxes of each chip look keep its plate and colours and thicken its foot bar (an
## on chip 6 -> 10 dp, an off chip 2 -> 6 dp).
func test_a_chip_shows_a_finger_on_it() -> void:
	var theme: Theme = load("res://game/ui/theme.tres") as Theme
	var bars: Dictionary[StringName, Vector2i] = {
		&"PauseChip": Vector2i(6, 10),
		&"PauseChipFossil": Vector2i(6, 10),
		&"PauseChipOff": Vector2i(2, 6)
	}
	for look: StringName in bars:
		var idle: StyleBoxFlat = theme.get_stylebox(&"normal", look) as StyleBoxFlat
		assert_int(idle.border_width_bottom).override_failure_message(look).is_equal(bars[look].x)
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var held: StyleBoxFlat = theme.get_stylebox(state, look) as StyleBoxFlat
			var said: String = "%s %s" % [look, state]
			assert_object(held).override_failure_message(said).is_not_same(idle)
			assert_int(held.border_width_bottom).override_failure_message(said).is_equal(
				bars[look].y
			)
			assert_that(held.bg_color).override_failure_message(said).is_equal(idle.bg_color)
			assert_that(held.border_color).override_failure_message(said).is_equal(
				idle.border_color
			)


## Upright, the foot stays free: the menu's content (Body, with the Developer menu in a debug
## build) ends at least 50 dp plus 16 dp above the safe rect's bottom, without a scroll, at every
## portrait size. The card shows the goal as one open checklist line; no ad is in the menu.
func test_the_foot_stays_free_upright() -> void:
	assert_bool(DevRoutes.is_enabled()).is_true()  # The tallest menu is the one measured.
	var profiles: Array[UiMetrics] = []
	profiles.assign(UiProfiles.portrait().values())
	profiles.append(UiProfiles.by_name(&"notch_design_portrait"))
	for profile: UiMetrics in profiles:
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		await _open_menu()
		await await_idle_frame()
		var safe: Rect2 = UiScale.safe_rect_base()
		var body: Control = _menu().find_child("Body", true, false) as Control
		assert_object(_button("DevMenuButton")).is_not_null()
		var gap: float = safe.end.y - body.get_global_rect().end.y
		(
			assert_float(gap)
			. override_failure_message("%s: %s px" % [profile.window_size, gap])
			. is_greater_equal(UiScale.dp(FOOT_DP) - TOLERANCE_PX)
		)
		assert_object(_menu().find_child("ObjectiveCircle", true, false)).is_not_null()
		assert_object(_menu().find_child("*Ad*", true, false)).is_null()
		_main.free()
		await await_idle_frame()


## No button word is cut at the four floor profiles (both ways, with and without a cutout) in a
## debug build, the Developer menu included: each visible button's word, in its own font, fits
## the button's width inside its plate's margins.
func test_no_button_word_is_cut_at_the_floors_with_the_developer_menu() -> void:
	assert_bool(DevRoutes.is_enabled()).is_true()
	for key: StringName in UiProfiles.smallest_phone():
		var profile: UiMetrics = UiProfiles.smallest_phone()[key]
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		await _open_menu()
		await await_idle_frame()
		(
			assert_bool(_button("DevMenuButton").is_visible_in_tree())
			. override_failure_message(key)
			. is_true()
		)
		for node: Node in _menu().find_children("*", "Button", true, false):
			var button: Button = node as Button
			if not button.is_visible_in_tree() or button.text.is_empty():
				continue
			var font: Font = button.get_theme_font(&"font")
			var size: int = button.get_theme_font_size(&"font_size")
			var word: float = (
				font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			)
			var room: float = (
				button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
			)
			(
				assert_float(word)
				. override_failure_message("%s %s '%s'" % [key, button.name, button.text])
				. is_less_equal(room + TOLERANCE_PX)
			)
		_main.free()
		await await_idle_frame()


## The HUD's controls are gone while PAUSE shows (the pill, the scope, the group column, BUILD, the
## command bar) and are back after Resume; the menu itself stays.
func test_the_hud_is_hidden_under_the_menu_and_back_after_resume() -> void:
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_main = auto_free(await MatchRig.open(self))
	var names: Array[String] = [
		"EconomyPill", "RadarScope", "GroupColumn", "BuildButton", "CommandBar"
	]
	for node_name: String in names:
		assert_float(_hud(node_name).modulate.a).override_failure_message(node_name).is_equal(1.0)
	_main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await await_idle_frame()
	for node_name: String in names:
		assert_float(_hud(node_name).modulate.a).override_failure_message(node_name).is_equal(0.0)
	assert_bool(_menu().visible).is_true()
	assert_float(_menu().modulate.a).is_equal(1.0)
	_button("ResumeButton").pressed.emit()
	await await_idle_frame()
	for node_name: String in names:
		assert_float(_hud(node_name).modulate.a).override_failure_message(node_name).is_equal(1.0)


func _hud(node_name: String) -> Control:
	return _main.get_node("Hud/" + node_name) as Control


## The Derrick League's player sees its own emblem and the orange; the Lumen Accord's the cyan.
func test_the_derrick_route_wears_the_fossil_emblem_and_accent() -> void:
	await _check_side(MatchRig.DERRICK, "fossil", &"AccentFossil", "Fossil")


func test_the_lumen_route_wears_the_renew_emblem_and_accent() -> void:
	await _check_side(MatchRig.LUMEN, "renew", &"AccentRenew", "")


## The card of `route` in landscape: the badge's picture is `emblem_<id>.svg`, and Resume's fill,
## the badge's ring and the ON chip are that side's accent (the type's values, not a copy).
func _check_side(route: String, id: String, accent: StringName, suffix: String) -> void:
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_main = auto_free(await MatchRig.open(self, route))
	_main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await await_idle_frame()
	var snap: MatchSnapshot = (_main.get_node("MatchRunner") as MatchRunner).snapshot
	var own: String = ""  # The first row of player 1 names the side, from the snapshot's own ids.
	for row: int in snap.unit_id.size():
		if snap.owner[row] == 1:
			own = snap.faction_ids[snap.type_faction[snap.type_index[row]]]
			break
	assert_str(own).is_equal(id)
	var badge: PanelContainer = _menu().find_child("Badge", true, false) as PanelContainer
	assert_str(badge.theme_type_variation).is_equal("PauseBadge" + suffix)
	var emblem: TextureRect = badge.find_child("Emblem", false, false) as TextureRect
	assert_str(emblem.texture.resource_path).is_equal(PauseMenu.EMBLEM_ART % id)
	assert_str(_button("ResumeButton").theme_type_variation).is_equal("PausePrimary" + suffix)
	assert_str(_button("VibrationButton").theme_type_variation).is_equal("PauseChip" + suffix)
	var fill: StyleBoxFlat = _button("ResumeButton").get_theme_stylebox(&"normal") as StyleBoxFlat
	assert_object(fill.bg_color).is_equal(_menu().get_theme_color(&"accent", accent))
	var ring: StyleBoxFlat = badge.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_object(ring.border_color).is_equal(_menu().get_theme_color(&"accent", accent))
	assert_object(emblem.modulate).is_equal(_menu().get_theme_color(&"light", accent))
	var resume: Button = _button("ResumeButton")
	var pressed: StyleBoxFlat = resume.get_theme_stylebox(&"pressed") as StyleBoxFlat
	assert_object(pressed.bg_color).is_equal(_menu().get_theme_color(&"light", accent))
	assert_object(resume.get_theme_color(&"font_color")).is_equal(
		_menu().get_theme_color(&"on_accent", accent)
	)
	assert_object(_button("VibrationButton").get_theme_color(&"font_color")).is_equal(
		_menu().get_theme_color(&"light", accent)
	)
	assert_object(_button("SurrenderButton").get_theme_color(&"font_color")).is_equal(
		_menu().get_theme_color(&"danger", &"HudTokens")
	)


## The first own row has no faction (-1): it is skipped and the next row names the side; with no
## own row the Lumen Accord's look stays.
func test_a_row_without_a_faction_is_skipped_and_none_falls_back() -> void:
	await _open_menu()
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.faction_ids = [&"renew", &"fossil"]
	snap.type_faction = PackedInt32Array([-1, 1])
	snap.type_index = PackedInt32Array([0, 1, 1])
	snap.owner = PackedInt32Array([1, 1, 2])
	snap.unit_id = PackedInt32Array([10, 11, 12])
	_menu()._show_side(snap, 1)
	assert_str(_menu().find_child("Badge", true, false).theme_type_variation).is_equal(
		"PauseBadgeFossil"
	)
	_menu()._show_side(snap, 3)  # No row of its own.
	assert_str(_menu().find_child("Badge", true, false).theme_type_variation).is_equal("PauseBadge")
	_menu()._show_side(null, 1)
	assert_str(_button("ResumeButton").theme_type_variation).is_equal("PausePrimary")


## A top-level child of the HUD (the pill's flash chip) ignores its parent's alpha: the menu clears
## it too, and it comes back at Resume.
func test_a_top_level_flash_is_hidden_under_the_menu() -> void:
	get_window().size = ScreenSizes.LANDSCAPE[0]
	await await_idle_frame()
	_main = auto_free(await MatchRig.open(self))
	var flash: Control = _main.find_child("Flash", true, false) as Control
	assert_bool(flash.top_level).is_true()
	_main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await await_idle_frame()
	assert_float(flash.modulate.a).is_equal(0.0)
	_button("ResumeButton").pressed.emit()
	await await_idle_frame()
	assert_float(flash.modulate.a).is_equal(1.0)


## A main scene with the pause menu open.
func _open_menu() -> void:
	_main = auto_free(await MatchRig.open(self))
	(_main.get_node("PlayerController") as PlayerController).command_sink = func(
		_command: Command
	) -> void:
		pass
	_main.get_node("Hud/EconomyPill").menu_pressed.emit()
	await await_idle_frame()
	await await_idle_frame()


func _menu() -> PauseMenu:
	return _main.get_node("Hud/PauseMenu") as PauseMenu


func _button(button_name: String) -> Button:
	return _menu().find_child(button_name, true, false) as Button
