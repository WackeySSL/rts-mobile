extends Node
## Developer tool (plan row P698): PNG shots of the Skirmish screen on each landscape at two map
## seeds, and of the MAP picker with its SIZE row, for Michael's look gate. Not part of the game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/skirmish_capture.tscn -- --out=<dir> --tag=<name>
## `--profile=<UiProfiles name>` lays it out as that phone (run at the profile's window size);
## `--upright` turns that profile's window (run at the turned size).
## Writes `<name>_<map>_<seed>.png` per landscape and seed, `<name>_picker.png` (MEDIUM) and
## `<name>_picker_large.png`. The rank stub (every map open) and the Play level stub are loaded
## by path at run time, never preloaded: the export filter leaves `tests/` out. The PNGs are never
## committed.

const FAKE_RANK: String = "res://tests/ui/support/fake_rank_progression.gd"
const PLAY_STUB: String = "res://tests/ui/menu/support/play_level_stub.gd"
const PROFILES: String = "res://tests/support/ui_profiles.gd"
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SEEDS: Array[int] = [1234, 98765]
const SETTLE_FRAMES: int = 12

var _out: String = ""
var _tag: String = ""
var _profile: String = ""  ## A `UiProfiles` name (e.g. smallest_cut): its scale and safe area.
var _upright: bool = false  ## `--upright`: that profile's window turned, its safe area dropped.


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--profile="):
			_profile = arg.trim_prefix("--profile=")
		elif arg == "--upright":
			_upright = true
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("skirmish_capture: pass --out=<dir> after -- to save the shots")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	if not _profile.is_empty():
		var metrics: UiMetrics = (load(PROFILES) as GDScript).call(&"by_name", StringName(_profile))
		if _upright:  # The profile held the other way (row 175: web_phone_small has no twin).
			metrics = UiMetrics.create(
				metrics.os_name,
				metrics.dpi,
				metrics.screen_scale,
				metrics.stretch_scale,
				Vector2i(metrics.window_size.y, metrics.window_size.x),
				Rect2i()
			)
		UiScale.set_override(metrics)
	var rank: Node = (load(FAKE_RANK) as GDScript).new()
	rank.set("rank_now", 99)
	var menu: Control = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	stack.push((load(PLAY_STUB) as GDScript).new() as Control)
	await _settle()
	var catalog: MapCatalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	for map_seed: int in SEEDS:
		MenuFlow.seed_source = func() -> int: return map_seed
		for map: StringName in catalog.map_ids():
			var screen: MapSelect = _push(stack, rank, catalog)
			await _settle()
			screen.map_id = map
			screen._refresh()
			await _settle()
			_save("_%s_%d" % [map, map_seed])
			stack.pop()
			await _settle()
	MenuFlow.seed_source = func() -> int: return SEEDS[0]
	var screen: MapSelect = _push(stack, rank, catalog)
	await _settle()
	screen._steppers[&"map"].value.pressed.emit()
	await _settle()
	_save("_picker")
	var picker: SkirmishPicker = stack.current() as SkirmishPicker
	if picker != null and picker.choice_buttons.has(&"large"):
		picker.choice_buttons[&"large"].pressed.emit()
		await _settle()
		_save("_picker_large")
	get_tree().quit()


func _push(stack: MenuStack, rank: Node, catalog: MapCatalog) -> MapSelect:
	var screen: MapSelect = MapSelect.new()
	screen.progression = rank
	screen.catalog = catalog
	stack.push(screen)
	return screen


func _settle() -> void:
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame


func _save(suffix: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s%s.png" % [_out, _tag, suffix]
	image.save_png(path)
	print("skirmish_capture: wrote ", path)
