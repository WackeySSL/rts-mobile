extends Control
## Developer menu: choose the computer's level (Easy, Normal or Hard; Normal at the start, the
## choice shown, plan P183), then jump to a Skirmish (one per side, plan P90), the test map, the
## strike test, the art gallery, the touch probe, the perf arena, the perf bases (the same scene
## with the base arena), the perf AI (the same scene with two computer players, plan P185, on Phase
## 4b's arena since P304), the perf AI base (the same on the base arena), the perf air (16
## aircraft, P253), the perf support (24 mines and repairs, P296) or the perf showcase (the
## Highland showcase's relief, two computers, P692). When the dev menu is not enabled (a release
## export without the `dev_menu` feature) it opens the main scene instead. Buttons of at least 48
## dp in the safe area, in either orientation (ADR 0015 section 5): one column upright, four
## sideways where they fit the width (else three or two), so the thirteen fit a phone browser held
## sideways; a window too short for them scrolls. The level row is three across in both
## orientations, its choice named in "Level: ..." beside the title. The look is the theme's, sized
## in dp by `HudTheme`; the gap is dp here.

const GAP_DP: float = 12.0
## The gap between the rows of the one upright column: eleven buttons (48 dp each) fit the 360 x 700
## phone browser without a scroll (P253: 8 dp for ten, where 12 dp left 11 dp of the last one
## clipped; P304's eleventh button needs 4 dp, the buttons staying 48 dp tall). P692's twelfth
## scrolls there, about 43 dp short, rather than lose the gap.
const UPRIGHT_ROW_GAP_DP: float = 4.0
## The level buttons, in the order of the row: name shown and the file of `data/ai/difficulty/`.
const LEVEL_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
const LEVEL_PATHS: Array[String] = [
	DevRoutes.LEVEL_EASY, DevRoutes.LEVEL_NORMAL, DevRoutes.LEVEL_HARD
]
const START_LEVEL: int = 1

## The boot scene opens the main menu; when it is the app's start (the project's main scene), Back
## here returns to that menu (ADR 0043 section 4). Both are seams for tests.
const BOOT_SCENE: String = "res://scenes/boot.tscn"
var menu_is_start: Callable = _menu_is_start
var go_to_menu: Callable = _go_to_menu

## The chosen index of `LEVEL_NAMES` and `LEVEL_PATHS`.
var _level_index: int = START_LEVEL

@onready var _safe_area: SafeAreaMargin = $SafeArea
@onready var _column: VBoxContainer = %Column
@onready var _grid: GridContainer = %Grid
@onready var _level_label: Label = %LevelLabel
@onready var _level_row: HBoxContainer = %LevelRow
@onready var _levels: Array[Button] = [%LevelEasyButton, %LevelNormalButton, %LevelHardButton]
@onready var _derrick_button: Button = %SkirmishDerrickButton
@onready var _lumen_button: Button = %SkirmishLumenButton
@onready var _test_map_button: Button = %TestMapButton
@onready var _strike_test_button: Button = %StrikeTestButton
@onready var _gallery_button: Button = %GalleryButton
@onready var _probe_button: Button = %TouchProbeButton
@onready var _arena_button: Button = %PerfArenaButton
@onready var _bases_button: Button = %PerfBasesButton
@onready var _ai_button: Button = %PerfAiButton
@onready var _ai_base_button: Button = %PerfAiBaseButton
@onready var _air_button: Button = %PerfAirButton
@onready var _support_button: Button = %PerfSupportButton
@onready var _showcase_button: Button = %PerfShowcaseButton


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and bool(menu_is_start.call()):
		go_to_menu.call_deferred()  # Never change scenes inside a notification dispatch.


func _menu_is_start() -> bool:
	return str(ProjectSettings.get_setting("application/run/main_scene", "")) == BOOT_SCENE


func _go_to_menu() -> void:
	var flow: Node = get_node_or_null("/root/MenuFlow")
	if flow != null:
		flow.call("return_to_menu")


func _ready() -> void:
	if not DevRoutes.is_enabled():
		_open_main.call_deferred()
		return
	# An entry whose scene does not exist yet stays visible but cannot be pressed.
	_gallery_button.disabled = not ResourceLoader.exists(DevRoutes.ART_GALLERY_SCENE)
	_probe_button.disabled = not ResourceLoader.exists(DevRoutes.TOUCH_PROBE_SCENE)
	_arena_button.disabled = not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
	_bases_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_BASES_SCENARIO)
	)
	_ai_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_AI_4B_SCENARIO)
	)
	_ai_base_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_AI_SCENARIO)
	)
	_air_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_AIR_SCENARIO)
	)
	_support_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_SUPPORT_SCENARIO)
	)
	_showcase_button.disabled = (
		not ResourceLoader.exists(DevRoutes.PERF_ARENA_SCENE)
		or not ResourceLoader.exists(DevRoutes.PERF_SHOWCASE_SCENARIO)
	)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in _levels.size():
		var button: Button = _levels[index]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == _level_index
		button.toggled.connect(_on_level_toggled.bind(index))
	_show_level()
	_derrick_button.pressed.connect(
		_on_skirmish_pressed.bind(DevRoutes.SKIRMISH_DERRICK, DevRoutes.OPPONENT_RENEW)
	)
	_lumen_button.pressed.connect(
		_on_skirmish_pressed.bind(DevRoutes.SKIRMISH_LUMEN, DevRoutes.OPPONENT_FOSSIL)
	)
	_test_map_button.pressed.connect(_on_test_map_pressed)
	_strike_test_button.pressed.connect(_on_strike_test_pressed)
	_gallery_button.pressed.connect(_on_gallery_pressed)
	_probe_button.pressed.connect(_on_probe_pressed)
	_arena_button.pressed.connect(_on_arena_pressed)
	_bases_button.pressed.connect(_on_bases_pressed)
	_ai_button.pressed.connect(_on_ai_pressed)
	_ai_base_button.pressed.connect(_on_ai_base_pressed)
	_air_button.pressed.connect(_on_air_pressed)
	_support_button.pressed.connect(_on_support_pressed)
	_showcase_button.pressed.connect(_on_showcase_pressed)
	get_viewport().size_changed.connect(_apply_dp)
	_apply_dp()


## Sizes are dp, so they follow a resize and a turn.
func _apply_dp() -> void:
	var gap: int = roundi(UiScale.dp(GAP_DP))
	_column.add_theme_constant_override("separation", gap)
	_level_row.add_theme_constant_override("separation", gap)
	_grid.add_theme_constant_override("h_separation", gap)
	var upright: bool = HudLayout.is_portrait()
	_grid.add_theme_constant_override(
		"v_separation", roundi(UiScale.dp(UPRIGHT_ROW_GAP_DP)) if upright else gap
	)
	_grid.columns = 1 if upright else _sideways_columns(gap)


## Four columns sideways where four of the widest button and the gaps fit the room inside the safe
## margin (both sides take the larger inset; four rows, so no scroll at web_phone), else three,
## else two; horizontal scroll is off, so a wider block would put buttons out of reach.
func _sideways_columns(gap: int) -> int:
	var widest: float = 0.0
	for button: Control in _grid.get_children():
		widest = maxf(widest, button.get_combined_minimum_size().x)
	var room: Rect2 = SafeAreaMargin.rect_inside(
		get_viewport().get_visible_rect(), _safe_area.margin_dp
	)
	for columns: int in [4, 3]:
		if columns * widest + (columns - 1) * gap <= room.size.x:
			return columns
	return 2


func _open_main() -> void:
	DevRoutes.open(get_tree(), DevRoutes.MAIN_SCENE)


func _on_level_toggled(on: bool, index: int) -> void:
	if on:
		_level_index = index
		_show_level()


## The label names the choice in words, so it does not rest on the pressed look alone.
func _show_level() -> void:
	_level_label.text = "Level: %s" % LEVEL_NAMES[_level_index]


func _on_skirmish_pressed(scenario_path: String, opponent_path: String) -> void:
	DevRoutes.open_skirmish(get_tree(), scenario_path, opponent_path, LEVEL_PATHS[_level_index])


func _on_test_map_pressed() -> void:
	DevRoutes.open(get_tree(), DevRoutes.MAIN_SCENE)


func _on_strike_test_pressed() -> void:
	DevRoutes.open_main_with(get_tree(), DevRoutes.STRIKE_TEST_SCENARIO)


func _on_gallery_pressed() -> void:
	DevRoutes.open(get_tree(), DevRoutes.ART_GALLERY_SCENE)


func _on_probe_pressed() -> void:
	DevRoutes.open(get_tree(), DevRoutes.TOUCH_PROBE_SCENE)


func _on_arena_pressed() -> void:
	DevRoutes.open(get_tree(), DevRoutes.PERF_ARENA_SCENE)


func _on_bases_pressed() -> void:
	DevRoutes.open_perf_bases(get_tree())


func _on_ai_pressed() -> void:
	DevRoutes.open_perf_ai(get_tree())


func _on_ai_base_pressed() -> void:
	DevRoutes.open_perf_ai(get_tree(), false)


func _on_air_pressed() -> void:
	DevRoutes.open_perf_air(get_tree())


func _on_support_pressed() -> void:
	DevRoutes.open_perf_support(get_tree())


func _on_showcase_pressed() -> void:
	DevRoutes.open_perf_showcase(get_tree())
