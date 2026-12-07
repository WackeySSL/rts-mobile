extends Node
## Developer tool (plan row NS5, no-scroll menus): Godot screenshots of the proposed menu screens,
## for Michael's look gate. Stubs built with the real theme, frame, footer, fonts and backdrop, at
## the smallest phone, 640x360 dp sideways and 360x640 dp upright (an Android 1920x1080 at 480 dpi
## profile of the UiScale override, 2x device scale: 1280x720 and 720x1280 px), with and without
## the menu banner where one shows. Not part of the game; `tools/capture/` is left out of every
## export. The window decides the orientation, so it runs once per orientation:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 \
##     --path . res://tools/capture/menu_mockups.tscn -- --out=<dir>
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --rendering-driver opengl3 --resolution 720x1280 \
##     --path . res://tools/capture/menu_mockups.tscn -- --out=<dir>
## and once more for the contact sheet of everything in <dir>:
##   godot --rendering-driver opengl3 --path . res://tools/capture/menu_mockups.tscn \
##     -- --sheet=<dir>
## `--only=<id>` shoots one screen. Besides the PNGs it prints, per shot, whether the content fits
## its room (in dp), any touch target under 48 dp and any control past the safe rect.
## It needs a checkout: the sizes, the profile and the ad harness are read from `tests/` by path.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SIZES_PATH: String = "res://tests/support/screen_sizes.gd"
const HARNESS_PATH: String = "res://tests/ads/ad_service_harness.gd"
const ScreenScript: GDScript = preload("res://tools/capture/menu_mockup_screen.gd")
const Screens: GDScript = preload("res://tools/capture/menu_mockup_screens.gd")
const Modals: GDScript = preload("res://tools/capture/menu_mockup_modals.gd")
const OUT_ARG: String = "--out="
const SHEET_ARG: String = "--sheet="
const ONLY_ARG: String = "--only="
const PHONE_DPI: int = 480  ## An Android phone of the 1920x1080 profile: 3 window px per dp.
const PROFILE_SCALE: float = 1.5  ## That profile's window over the 2x shot, and its stretch.
const SETTLE_FRAMES: int = 4
const TOUCH_DP: float = 48.0
const SHEET_FILE: String = "contact-sheet.png"
## `banner`: "on" (the band shows), "off" (the screen may host it and the shot has none) and "none"
## (the plan gives the screen no banner). `portrait_only` and `landscape_only` limit a spec.
const SPECS: Array[Dictionary] = [
	{"id": "main", "name": "Main menu", "banner": "off"},
	{"id": "main", "name": "Main menu", "banner": "on"},
	{"id": "play", "name": "PLAY level", "banner": "none"},
	{"id": "more", "name": "MORE level", "banner": "none"},
	{"id": "skirmish", "name": "Skirmish", "banner": "none"},
	{"id": "settings", "name": "Settings, SOUND tab", "banner": "none"},
	{"id": "missions", "name": "Missions", "banner": "none"},
	{"id": "briefing_goals", "name": "Briefing, MAP & GOALS", "banner": "none"},
	{"id": "briefing_text", "name": "Briefing, BRIEFING", "banner": "none"},
	{"id": "rank", "name": "Rank, RANK tab", "banner": "none"},
	{"id": "how_to_play", "name": "How to play, page 1", "banner": "none"},
	{"id": "licences", "name": "Licences list, page 1", "banner": "none"},
	{"id": "licence_text", "name": "Licence text (the scroll)", "banner": "none"},
	{"id": "pause", "name": "Pause menu", "banner": "none", "landscape_only": true},
	{"id": "pause", "name": "Pause menu", "banner": "on", "portrait_only": true},
	{
		"id": "pause_mission",
		"name": "Pause menu, mission",
		"banner": "none",
		"landscape_only": true
	},
	{"id": "pause_mission", "name": "Pause menu, mission", "banner": "off", "portrait_only": true},
	{"id": "result", "name": "Result, mission won", "banner": "none"},
]

var _out: String = ""
var _only: String = ""
var _ads_harness: RefCounted = null
var _ads: Node = null
var _upright: bool = false
var _index: int = 0
var _report: Array[String] = []
var _failures: Array[String] = []


## The PNG name of spec `index` in the orientation.
static func file_of(index: int, upright: bool) -> String:
	var spec: Dictionary = SPECS[index]
	var banner: String = "-banner" if spec["banner"] == "on" else ""
	var turn: String = "portrait" if upright else "landscape"
	return "%02d-%s%s-%s.png" % [index + 1, spec["id"], banner, turn]


static func listed(spec: Dictionary, upright: bool) -> bool:
	return not (
		(upright and spec.has("landscape_only")) or (not upright and spec.has("portrait_only"))
	)


func _ready() -> void:
	var sheet: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(SHEET_ARG):
			sheet = arg.trim_prefix(SHEET_ARG)
		elif arg.begins_with(ONLY_ARG):
			_only = arg.trim_prefix(ONLY_ARG)
	if _out.is_empty() and sheet.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("menu_mockups: pass --out=<dir> or --sheet=<dir> after -- to run")
		return
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
		await _shoot_all()
		for line: String in _report:
			print("menu_mockups: ", line)
	if not sheet.is_empty():
		await _make_sheet(sheet)
	for line: String in _failures:
		printerr("menu_mockups: ", line)
	get_tree().quit(1 if not _failures.is_empty() else 0)


## The profile: an Android phone of 1920x1080 at 480 dpi (and its turn), whose base size is the
## window's, so a dp is 2 base px and the window is the 2x shot.
func _profile() -> UiMetrics:
	var window: Vector2i = get_window().size
	var phone: Vector2i = Vector2i(Vector2(window) * PROFILE_SCALE)
	return UiMetrics.create("Android", PHONE_DPI, 1.0, PROFILE_SCALE, phone, Rect2i())


func _shoot_all() -> void:
	_upright = UiScale.is_portrait_size(get_window().size)
	UiScale.set_override(_profile())
	_ads_harness = (load(HARNESS_PATH) as GDScript).new() as RefCounted
	_ads = _ads_harness.call(&"make", true) as Node
	_ads.set(&"fake_auto_close", false)  # The "Test ad" strip is drawn, as on the web preview.
	add_child(_ads)
	for index: int in SPECS.size():
		var spec: Dictionary = SPECS[index]
		if not listed(spec, _upright):
			continue
		if _only.is_empty() or String(spec["id"]) == _only:
			_index = index
			await _shoot(spec)
	_ads.queue_free()
	_ads_harness.call(&"dispose")
	UiScale.clear_override()


func _shoot(spec: Dictionary) -> void:
	var menu: Node = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	var stack: MenuStack = menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	MenuBackdrop.attach(stack)
	var verdict: String = ""
	var root: Control = null
	if String(spec["id"]).begins_with("pause") or spec["id"] == "result":
		root = await _modal(menu, spec)
		verdict = await _modal_fit(root, spec)
	else:
		var screen: MenuScreen = _screen(spec)
		root = screen
		stack.push(screen)
		verdict = await _screen_fit(screen)
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(file_of(_index, _upright))
	if image.save_png(path) != OK:
		_failures.append("could not save " + path)
	var problems: Array[String] = _audit(root)
	_report.append(
		"%s %s | %s%s" % [file_of(_index, _upright), image.get_size(), verdict, _join(problems)]
	)
	menu.queue_free()
	await get_tree().process_frame


func _join(problems: Array[String]) -> String:
	return "" if problems.is_empty() else " | " + " ; ".join(problems)


## The stub screen of `spec`, not yet in the tree.
func _screen(spec: Dictionary) -> MenuScreen:
	var screen: MenuScreen = ScreenScript.new() as MenuScreen
	var id: String = spec["id"]
	var builders: Dictionary[String, StringName] = {
		"main": &"main_menu",
		"play": &"play_level",
		"more": &"more_level",
		"skirmish": &"skirmish",
		"settings": &"settings",
		"missions": &"missions",
		"rank": &"rank",
		"how_to_play": &"how_to_play",
		"licences": &"licences_list",
		"licence_text": &"licence_text",
	}
	var backs: Dictionary[String, String] = {
		"play": "MAIN MENU",
		"more": "MAIN MENU",
		"skirmish": "PLAY",
		"missions": "PLAY",
		"settings": "MORE",
		"rank": "MORE",
		"how_to_play": "CONTROLS",
		"licences": "MORE",
		"licence_text": "LICENCES",
		"briefing_goals": "MISSIONS",
		"briefing_text": "MISSIONS",
	}
	if id.begins_with("briefing"):
		var tab: int = 0 if id == "briefing_goals" else 1
		screen.set(&"builder", Callable(Screens, &"briefing").bind(tab))
	else:
		screen.set(&"builder", Callable(Screens, builders[id]))
	screen.set(&"back_text", backs.get(id, ""))
	screen.set(&"screen_title", spec["name"])
	screen.set(&"root_footer", id == "main")
	if spec["banner"] == "on":
		var band: AdBannerBand = AdBannerBand.new()
		band.set(&"service", _ads)
		band.start_page = false  # 16 dp of air (Michael, 2026-12-07), not today's 48.
		screen.set(&"band", band)
	return screen


## Waits for the stub to be built, measures its content against its room and fills the room.
func _screen_fit(screen: MenuScreen) -> String:
	while not bool(screen.get(&"built")):
		await get_tree().process_frame
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await screen.call(&"measure")
	var content: float = float(screen.get(&"content_dp"))
	var room: float = float(screen.get(&"room_dp"))
	screen.call(&"fill_room")
	var slack: float = room - content
	var verdict: String = "FITS" if slack >= -0.5 else "DOES NOT FIT"
	return "%s: content %.0f dp, room %.0f dp, spare %.0f dp" % [verdict, content, room, slack]


## The pause menu or the result over a flat stand-in for the battle.
func _modal(menu: Node, spec: Dictionary) -> Control:
	var id: String = spec["id"]
	var parts: Array = Modals.result() if id == "result" else Modals.pause(id == "pause_mission")
	var root: Control = parts[0] as Control
	if spec["banner"] == "on":
		var band: AdBannerBand = AdBannerBand.new()
		band.set(&"service", _ads)
		(parts[2] as VBoxContainer).add_child(band)
	menu.add_child(root)
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	return root


func _modal_fit(root: Control, spec: Dictionary) -> String:
	var rows: VBoxContainer = (
		root.find_children("*", "VBoxContainer", true, false)[0] as VBoxContainer
	)
	var safe: float = UiScale.safe_rect_base().size.y
	var need: float = rows.get_combined_minimum_size().y
	var per_dp: float = UiScale.base_px_per_dp()
	var slack: float = (safe - need) / per_dp
	var verdict: String = "FITS" if slack >= -0.5 else "DOES NOT FIT"
	var note: String = " (banner row included)" if spec["banner"] == "on" else ""
	return (
		"%s: content %.0f dp, room %.0f dp, spare %.0f dp%s"
		% [verdict, need / per_dp, safe / per_dp, slack, note]
	)


## Touch targets under 48 dp and controls outside the safe rect.
func _audit(root: Control) -> Array[String]:
	var problems: Array[String] = []
	var least: float = UiScale.dp(TOUCH_DP) - 0.6
	var safe: Rect2 = UiScale.safe_rect_base().grow(1.0)
	for node: Node in root.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control.size == Vector2.ZERO:
			continue
		var target: bool = control is BaseButton or control is Slider
		if control is BaseButton and (control as BaseButton).flat:
			target = control.mouse_filter != Control.MOUSE_FILTER_IGNORE
		if target and control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			if control.size.x < least or control.size.y < least:
				var shown: String = control.get(&"text") if control.get(&"text") != null else ""
				problems.append(
					(
						"target %s '%s' %.0fx%.0f dp"
						% [
							control.get_class(),
							shown,
							control.size.x / UiScale.base_px_per_dp(),
							control.size.y / UiScale.base_px_per_dp()
						]
					)
				)
		var rect: Rect2 = control.get_global_rect()
		if control is Button and not safe.encloses(rect) and rect.size.x > 1.0:
			problems.append(
				"outside the safe rect: %s '%s'" % [control.get_class(), control.get(&"text")]
			)
	return problems


# --- The contact sheet -----------------------------------------------------------------------


## One sheet of every shot in `dir`: landscape in two columns on the left, portrait in three on
## the right, each cell labelled with its screen, orientation and banner state.
func _make_sheet(dir: String) -> void:
	var cell_gap: int = 48
	var label_h: int = 70
	var margin: int = 40
	var land: Array[Dictionary] = []
	var port: Array[Dictionary] = []
	for index: int in SPECS.size():
		for upright: bool in [false, true]:
			var file: String = dir.path_join(file_of(index, upright))
			if listed(SPECS[index], upright) and FileAccess.file_exists(file):
				(port if upright else land).append({"index": index, "file": file})
	if land.is_empty() and port.is_empty():
		_failures.append("no shots in " + dir)
		return
	var sizes: Array = (load(SIZES_PATH) as GDScript).get_script_constant_map()["ALL"]
	var half_l: Vector2i = sizes[0] / 2
	var half_p: Vector2i = sizes[3] / 2
	var land_cols: int = 2
	var port_cols: int = 3
	var land_rows: int = ceili(land.size() / float(land_cols))
	var port_rows: int = ceili(port.size() / float(port_cols))
	var land_w: int = land_cols * half_l.x + (land_cols - 1) * cell_gap
	var port_w: int = port_cols * half_p.x + (port_cols - 1) * cell_gap
	var land_h: int = land_rows * (half_l.y + label_h + cell_gap)
	var port_h: int = port_rows * (half_p.y + label_h + cell_gap)
	var head: int = 90
	var size: Vector2i = Vector2i(
		margin * 3 + land_w + port_w, head + margin + maxi(land_h, port_h)
	)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.07, 0.08, 0.1)
	back.size = Vector2(size)
	viewport.add_child(back)
	_sheet_label(
		viewport,
		"NS5 menu mockups: Godot screenshots of the real theme, 640x360 dp and 360x640 dp",
		Vector2(margin, 22),
		34,
		Color(0.96, 0.71, 0.33)
	)
	var origin_l: Vector2 = Vector2(margin, head)
	var origin_p: Vector2 = Vector2(margin * 2 + land_w, head)
	for slot: int in land.size():
		var at: Vector2 = (
			origin_l
			+ Vector2(
				(slot % land_cols) * (half_l.x + cell_gap),
				(slot / land_cols) * (half_l.y + label_h + cell_gap)
			)
		)
		_sheet_cell(viewport, land[slot], false, at, half_l, label_h)
	for slot: int in port.size():
		var at: Vector2 = (
			origin_p
			+ Vector2(
				(slot % port_cols) * (half_p.x + cell_gap),
				(slot / port_cols) * (half_p.y + label_h + cell_gap)
			)
		)
		_sheet_cell(viewport, port[slot], true, at, half_p, label_h)
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image.save_png(dir.path_join(SHEET_FILE)) != OK:
		_failures.append("could not save the contact sheet")
	print("menu_mockups: ", SHEET_FILE, " ", image.get_size())
	viewport.queue_free()


func _sheet_cell(
	viewport: SubViewport,
	entry: Dictionary,
	upright: bool,
	at: Vector2,
	thumb: Vector2i,
	label_h: int
) -> void:
	var spec: Dictionary = SPECS[int(entry["index"])]
	var words: Dictionary[String, String] = {
		"on": "banner shown", "off": "banner not shown", "none": "no banner here"
	}
	var banner: String = words[spec["banner"]]
	var turn: String = "portrait 360x640 dp" if upright else "landscape 640x360 dp"
	var first: String = "%02d  %s" % [int(entry["index"]) + 1, spec["name"]]
	_sheet_label(viewport, first, at, 24, Color(0.96, 0.95, 0.9))
	var second: String = "%s  |  %s" % [turn, banner]
	_sheet_label(viewport, second, at + Vector2(0, 32), 19, Color(0.7, 0.75, 0.8))
	var image: Image = Image.load_from_file(String(entry["file"]))
	image.resize(thumb.x, thumb.y, Image.INTERPOLATE_LANCZOS)
	var frame: ColorRect = ColorRect.new()
	frame.color = Color(0.3, 0.34, 0.38)
	frame.position = at + Vector2(-2, label_h - 2)
	frame.size = Vector2(thumb) + Vector2(4, 4)
	viewport.add_child(frame)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ImageTexture.create_from_image(image)
	picture.position = at + Vector2(0, label_h)
	viewport.add_child(picture)


func _sheet_label(parent: Node, text: String, at: Vector2, px: int, colour: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override(&"font_size", px)
	label.add_theme_color_override(&"font_color", colour)
	parent.add_child(label)
