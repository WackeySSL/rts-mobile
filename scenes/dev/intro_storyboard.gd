extends Node
## Developer tool (lane s17, proof branch only): storyboard stills for the intro options of
## `docs/plans/2026-11-29-intro-and-video.md`. Not part of the game and never merged as is.
## It runs the real main scene on Curlew Crags with the computer on both seats (Ironward against
## Facet, Hard), the fog and the HUD off, fast-forwards the match and saves the viewport with a
## mock overlay (text cards, panel frames, the menu) drawn over it in the game's own fonts:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
##     res://scenes/dev/intro_storyboard.tscn -- --out=<dir> --shape=wide
## and again with `--resolution 720x1280 --shape=tall` for the portrait stills.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_curlew_crags.tres"
const AI_FOSSIL: String = "res://data/ai/opponent_fossil.tres"
const AI_RENEW: String = "res://data/ai/opponent_renew.tres"
const LEVEL: String = "res://data/ai/difficulty/hard.tres"
const EMBLEM_FOSSIL: String = "res://assets/art/svg/icons/emblem_fossil.svg"
const EMBLEM_RENEW: String = "res://assets/art/svg/icons/emblem_renew.svg"
const WORDMARK: String = "res://assets/art/brand/appcode_wordmark_white.svg"
const FONT_TITLE: String = "res://assets/art/fonts/roboto-condensed/RobotoCondensed-Bold.ttf"
const FONT_BODY: String = "res://assets/art/fonts/inter/Inter-Regular.ttf"
const FONT_BOLD: String = "res://assets/art/fonts/inter/Inter-Bold.ttf"
const OUT_ARG: String = "--out="
const SHAPE_ARG: String = "--shape="
const TIME_SCALE: float = 10.0
const CATCH_UP: int = 12
const SETTLE_FRAMES: int = 10
## The clash shot waits for two enemy units this close (in tiles), or for CLASH_LATEST ticks.
const CLASH_TILES: int = 5
const CLASH_LATEST: int = 15 * 60 * 9
const ORANGE: Color = Color8(232, 132, 52)
const CYAN: Color = Color8(64, 196, 222)
const INK: Color = Color8(240, 238, 232)
const SCRIM: Color = Color(0.05, 0.06, 0.08, 0.72)

const HOOK_FOSSIL: String = (
	"A long dry season has emptied Ironward's old wells. The deep fields lie beyond the"
	+ " Treadline, where Facet has raised its wind parks."
)
const HOOK_RENEW: String = (
	"One night the wind parks on the Treadline stopped turning. Facet sends its fastest crews"
	+ " up the highland to find out why."
)

## Each shot: file, the earliest tick, the camera aim ("base1", "base2", "clash"), the zoom and
## the overlay kind. Wide and tall runs shoot their own lists.
const SHOTS_WIDE: Array[Dictionary] = [
	{"file": "a1-highland", "tick": 2700, "aim": "base2", "zoom": 0.75, "kind": "card_place"},
	{"file": "a2-ironward", "tick": 2700, "aim": "base1", "zoom": 1.0, "kind": "card_fossil"},
	{"file": "a3-clash", "tick": 0, "aim": "clash", "zoom": 1.25, "kind": "tagline"},
	{"file": "b1-panel-ironward", "tick": 0, "aim": "base1", "zoom": 1.4, "kind": "panel_fossil"},
	{"file": "b3-panel-choose", "tick": 0, "aim": "clash", "zoom": 1.0, "kind": "panel_choose"},
	{"file": "c1-live-menu", "tick": 0, "aim": "clash", "zoom": 0.85, "kind": "menu_wide"},
]
const SHOTS_TALL: Array[Dictionary] = [
	{"file": "a4-clash-portrait", "tick": 0, "aim": "clash", "zoom": 1.1, "kind": "tagline"},
	{
		"file": "b2-panel-facet-portrait",
		"tick": 0,
		"aim": "base2",
		"zoom": 1.3,
		"kind": "panel_renew"
	},
	{"file": "c2-live-menu-portrait", "tick": 0, "aim": "clash", "zoom": 0.9, "kind": "menu_tall"},
]

## The splash key art (`--shape=key`, a square window): both sides, no overlay.
const SHOTS_KEY: Array[Dictionary] = [
	{"file": "k-keyart-render", "tick": 4800, "aim": "mid", "zoom": 0.9, "kind": "none"},
]

## Clean stills (`--shape=clean`, 16:9), no overlay: start frames for image-to-video tests.
const SHOTS_CLEAN: Array[Dictionary] = [
	{"file": "v-start-facet", "tick": 2700, "aim": "base2", "zoom": 1.0, "kind": "none"},
	{"file": "v-start-ironward", "tick": 2700, "aim": "base1", "zoom": 1.0, "kind": "none"},
	{"file": "v-start-mid", "tick": 4800, "aim": "mid", "zoom": 0.6, "kind": "none"},
]

var _out: String = ""
var _shots: Array[Dictionary] = []
var _main: Node
var _runner: MatchRunner
var _overlay: CanvasLayer
var _index: int = 0
var _wait: int = 0
var _clash_px: Vector2 = Vector2.ZERO


func _ready() -> void:
	var shape: String = "wide"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(SHAPE_ARG):
			shape = arg.trim_prefix(SHAPE_ARG)
	if _out.is_empty():
		print("intro_storyboard: pass --out=<dir> after -- to save the stills")
		set_process(false)
		return
	_shots = SHOTS_TALL if shape == "tall" else SHOTS_WIDE
	if shape == "key":
		_shots = SHOTS_KEY
	elif shape == "clean":
		_shots = SHOTS_CLEAN
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = load(SCENARIO)
	_runner.match_seed = 7
	var opponents: Array[AiDef] = [load(AI_FOSSIL) as AiDef, load(AI_RENEW) as AiDef]
	var level: AiDifficultyDef = load(LEVEL) as AiDifficultyDef
	_runner.opponents = opponents
	_runner.opponent_levels = [level, level]
	_runner.first_opponent = 1
	_runner.max_catch_up_ticks = CATCH_UP
	_runner.tick_mode = MatchRunner.TickMode.SYNC  # The tool reads the world between frames.
	add_child(_main)
	(_main.get_node("FogLayer") as CanvasItem).visible = false
	_reveal(_main)
	(_main.get_node("Hud") as CanvasLayer).visible = false
	_overlay = CanvasLayer.new()
	_overlay.layer = 50
	add_child(_overlay)
	Engine.time_scale = TIME_SCALE


func _process(_delta: float) -> void:
	var world: World = _runner.world
	if world == null or _index >= _shots.size():
		return
	var shot: Dictionary = _shots[_index]
	if _wait == 0:
		if world.tick < int(shot["tick"]):
			return
		if shot["aim"] == "clash" and _clash_px == Vector2.ZERO:
			if not _find_clash(world) and world.tick < CLASH_LATEST:
				return
			if _clash_px == Vector2.ZERO:
				_clash_px = _centre_of(world, 1).lerp(_centre_of(world, 2), 0.5)
		Engine.time_scale = 1.0
		_aim(world, shot)
		_build_overlay(String(shot["kind"]))
	_wait += 1
	if _wait < SETTLE_FRAMES:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join("%s.png" % shot["file"])
	image.save_png(path)
	print("intro_storyboard: %s at tick %d" % [path, world.tick])
	_wait = 0
	_index += 1
	Engine.time_scale = TIME_SCALE
	if _index >= _shots.size():
		get_tree().quit()


## Every view layer with `reveal_enemies` shows both sides (the camera is an observer here).
func _reveal(node: Node) -> void:
	if "reveal_enemies" in node:
		node.set("reveal_enemies", true)
	for child: Node in node.get_children():
		_reveal(child)


func _aim(world: World, shot: Dictionary) -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var zoom: float = float(shot["zoom"])
	camera.zoom = Vector2(zoom, zoom)
	match String(shot["aim"]):
		"base1":
			camera.centre_on(_base_of(world, 1))
		"base2":
			camera.centre_on(_base_of(world, 2))
		"mid":
			camera.centre_on(_base_of(world, 1).lerp(_base_of(world, 2), 0.5))
		_:
			camera.centre_on(_clash_px)


## The middle of `player`'s buildings, in world pixels.
func _base_of(world: World, player: int) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var count: int = 0
	for row: int in world.unit_id.size():
		if world.owner[row] == player and world.type_foot_w[world.type_index[row]] > 0:
			sum += IsoProjection.ground_to_px(world.pos_x[row], world.pos_y[row])
			count += 1
	return sum / float(count) if count > 0 else _centre_of(world, player)


func _centre_of(world: World, player: int) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var count: int = 0
	for row: int in world.unit_id.size():
		if world.owner[row] == player:
			sum += IsoProjection.ground_to_px(world.pos_x[row], world.pos_y[row])
			count += 1
	return sum / maxf(1.0, float(count))


## True when a mobile unit of either side fires at a mobile enemy within CLASH_TILES; it keeps the
## middle of the pair.
func _find_clash(world: World) -> bool:
	var limit: int = CLASH_TILES * 1000
	var rows: Dictionary[int, int] = {}
	for row: int in world.unit_id.size():
		rows[world.unit_id[row]] = row
	for a: int in world.unit_id.size():
		if world.owner[a] == 0 or world.type_foot_w[world.type_index[a]] > 0:
			continue
		var target_id: int = world.target[a]
		if target_id == 0 or not rows.has(target_id):
			continue
		var b: int = rows[target_id]
		if world.owner[b] == 0 or world.owner[b] == world.owner[a]:
			continue
		if world.type_foot_w[world.type_index[b]] > 0:
			continue
		var dx: int = world.pos_x[a] - world.pos_x[b]
		var dy: int = world.pos_y[a] - world.pos_y[b]
		if absi(dx) < limit and absi(dy) < limit:
			var pa: Vector2 = IsoProjection.ground_to_px(world.pos_x[a], world.pos_y[a])
			var pb: Vector2 = IsoProjection.ground_to_px(world.pos_x[b], world.pos_y[b])
			_clash_px = pa.lerp(pb, 0.5)
			return true
	return false


func _build_overlay(kind: String) -> void:
	for child: Node in _overlay.get_children():
		child.queue_free()
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(root)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var tall: bool = size.y > size.x
	match kind:
		"card_place":
			_lower_card(
				root, size, "THE TREADLINE", "A worn strip of highland between two worlds.", INK
			)
		"card_fossil":
			_lower_card(root, size, "IRONWARD", "Oil and gas. Heavy steel, deep wells.", ORANGE)
		"tagline":
			_tagline(root, size, tall)
		"panel_fossil":
			_panel(root, size, tall, "IRONWARD", HOOK_FOSSIL, ORANGE, 1)
		"panel_renew":
			_panel(root, size, tall, "FACET", HOOK_RENEW, CYAN, 2)
		"panel_choose":
			_panel_choose(root, size, tall)
		"menu_wide", "menu_tall":
			_live_menu(root, size, tall)
	_skip_chip(root, size, kind.begins_with("menu") or kind == "none")


func _rect(parent: Control, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.position = pos
	rect.size = size
	rect.color = color
	parent.add_child(rect)
	return rect


func _label(
	parent: Control,
	text: String,
	font_path: String,
	px: int,
	color: Color,
	pos: Vector2,
	width: float,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", load(font_path) as Font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = align
	label.position = pos
	label.size = Vector2(width, 0)
	parent.add_child(label)
	return label


func _texture(parent: Control, path: String, pos: Vector2, side: float) -> void:
	var rect: TextureRect = TextureRect.new()
	rect.texture = load(path) as Texture2D
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.position = pos
	rect.size = Vector2(side, side)
	parent.add_child(rect)


func _lower_card(root: Control, size: Vector2, title: String, line: String, accent: Color) -> void:
	var h: float = 150.0
	_rect(root, Vector2(0, size.y - h), Vector2(size.x, h), SCRIM)
	_rect(root, Vector2(48, size.y - h + 34), Vector2(6, 82), accent)
	_label(root, title, FONT_TITLE, 44, accent, Vector2(72, size.y - h + 26), size.x - 120)
	_label(root, line, FONT_BODY, 24, INK, Vector2(72, size.y - h + 82), size.x - 120)


func _tagline(root: Control, size: Vector2, tall: bool) -> void:
	_rect(root, Vector2.ZERO, size, Color(0.03, 0.04, 0.06, 0.45))
	var side: float = 96.0
	var mid: float = size.y * (0.38 if tall else 0.30)
	_rect(root, Vector2(0, mid - side * 0.5 - 28), Vector2(size.x, side + 300), SCRIM)
	_texture(root, EMBLEM_FOSSIL, Vector2(size.x * 0.5 - side - 40, mid - side * 0.5), side)
	_texture(root, EMBLEM_RENEW, Vector2(size.x * 0.5 + 40, mid - side * 0.5), side)
	_label(
		root,
		"TREADLINE",
		FONT_TITLE,
		72,
		INK,
		Vector2(0, mid + 70),
		size.x,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_label(
		root,
		"Oil and gas against wind and sun.\nChoose your side.",
		FONT_BODY,
		28,
		INK,
		Vector2(40, mid + 160),
		size.x - 80,
		HORIZONTAL_ALIGNMENT_CENTER
	)


## A story panel: the picture in a frame, the text beside it (wide) or under it (tall), page dots.
func _panel(
	root: Control, size: Vector2, tall: bool, title: String, text: String, accent: Color, page: int
) -> void:
	var bg: Color = Color8(16, 18, 22)
	var frame: Rect2
	var text_pos: Vector2
	var text_w: float
	if tall:
		frame = Rect2(32, 120, size.x - 64, size.y * 0.5)
		text_pos = Vector2(48, frame.end.y + 40)
		text_w = size.x - 96
	else:
		frame = Rect2(40, 60, size.x * 0.58, size.y - 140)
		text_pos = Vector2(frame.end.x + 48, 150)
		text_w = size.x - frame.end.x - 96
	# Mask everything but the frame with the panel background.
	_rect(root, Vector2.ZERO, Vector2(size.x, frame.position.y), bg)
	_rect(root, Vector2(0, frame.end.y), Vector2(size.x, size.y - frame.end.y), bg)
	_rect(root, Vector2(0, frame.position.y), Vector2(frame.position.x, frame.size.y), bg)
	_rect(
		root,
		Vector2(frame.end.x, frame.position.y),
		Vector2(size.x - frame.end.x, frame.size.y),
		bg
	)
	_rect(root, Vector2(frame.position.x, frame.end.y), Vector2(frame.size.x, 6), accent)
	_label(root, title, FONT_TITLE, 46, accent, text_pos, text_w)
	_label(root, text, FONT_BODY, 26, INK, text_pos + Vector2(0, 68), text_w)
	_dots(root, size, page)


func _panel_choose(root: Control, size: Vector2, _tall: bool) -> void:
	_rect(root, Vector2.ZERO, size, Color(0.03, 0.04, 0.06, 0.62))
	_label(
		root,
		"The Treadline is waiting.",
		FONT_TITLE,
		52,
		INK,
		Vector2(0, 90),
		size.x,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_label(
		root,
		"Oil and gas against wind and sun. Choose your side.",
		FONT_BODY,
		26,
		INK,
		Vector2(40, 160),
		size.x - 80,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	var w: float = 300.0
	var gap: float = 60.0
	var y: float = size.y * 0.5
	_side_button(
		root, Vector2(size.x * 0.5 - w - gap * 0.5, y), w, "IRONWARD", ORANGE, EMBLEM_FOSSIL
	)
	_side_button(root, Vector2(size.x * 0.5 + gap * 0.5, y), w, "FACET", CYAN, EMBLEM_RENEW)
	_dots(root, size, 4)


func _side_button(
	root: Control, pos: Vector2, w: float, title: String, accent: Color, emblem: String
) -> void:
	_rect(root, pos, Vector2(w, 180), Color(0.08, 0.09, 0.11, 0.92))
	_rect(root, pos + Vector2(0, 174), Vector2(w, 6), accent)
	_texture(root, emblem, pos + Vector2(w * 0.5 - 40, 18), 80.0)
	_label(
		root, title, FONT_TITLE, 36, accent, pos + Vector2(0, 112), w, HORIZONTAL_ALIGNMENT_CENTER
	)


func _dots(root: Control, size: Vector2, page: int) -> void:
	var y: float = size.y - 48
	for i: int in 4:
		var color: Color = INK if i + 1 == page else Color(INK, 0.3)
		_rect(root, Vector2(size.x * 0.5 - 52 + i * 28, y), Vector2(14, 14), color)
	_label(
		root,
		"Tap to continue",
		FONT_BODY,
		20,
		Color(INK, 0.7),
		Vector2(size.x - 260, y - 6),
		220,
		HORIZONTAL_ALIGNMENT_RIGHT
	)


## The main menu over the live battle (a mock column, not the real MainMenu screen).
func _live_menu(root: Control, size: Vector2, tall: bool) -> void:
	var col_w: float = minf(420.0, size.x - 64)
	var x: float = (size.x - col_w) * 0.5 if tall else 72.0
	_rect(root, Vector2(x - 32, 0), Vector2(col_w + 64, size.y), Color(0.04, 0.05, 0.07, 0.78))
	var y: float = 70.0 if not tall else 120.0
	_label(root, "TREADLINE", FONT_TITLE, 60, INK, Vector2(x, y), col_w)
	_label(
		root,
		"Oil and gas against wind and sun. Choose your side.",
		FONT_BODY,
		20,
		Color(INK, 0.85),
		Vector2(x, y + 76),
		col_w
	)
	y += 150.0
	for entry: String in ["Missions", "Skirmish", "Tutorial", "How to play", "Settings"]:
		_rect(root, Vector2(x, y), Vector2(col_w, 56), Color(0.12, 0.13, 0.16, 0.95))
		_label(root, entry, FONT_BOLD, 24, INK, Vector2(x + 20, y + 13), col_w - 40)
		y += 68.0
	# A story caption cycles at the foot of the battle side.
	var cap_x: float = 40.0 if tall else x + col_w + 72
	var cap_w: float = size.x - cap_x - 40
	var cap_y: float = size.y - (360.0 if tall else 130.0)
	if tall:
		_rect(root, Vector2(0, cap_y - 16), Vector2(size.x, 110), SCRIM)
	_label(
		root,
		"Ironward's old wells ran dry. The deep fields lie beyond the Treadline.",
		FONT_BODY,
		22,
		INK,
		Vector2(cap_x, cap_y),
		cap_w
	)


func _skip_chip(root: Control, size: Vector2, none: bool) -> void:
	if none:
		return
	_rect(root, Vector2(size.x - 140, 24), Vector2(112, 52), Color(0.05, 0.06, 0.08, 0.7))
	_label(
		root,
		"Skip",
		FONT_BOLD,
		22,
		INK,
		Vector2(size.x - 140, 37),
		112,
		HORIZONTAL_ALIGNMENT_CENTER
	)
