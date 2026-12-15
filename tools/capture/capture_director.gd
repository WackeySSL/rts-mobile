extends Node
## The capture director (plan row C1, ADR 0058 section 6; grown from the s17 proof tool
## `scenes/dev/intro_storyboard.gd`). It plays a DemoScript on the real main scene: the computer on
## both seats in SYNC tick mode, the fog and the HUD as the script says, every view layer revealing
## both sides, and the camera on the script's keys. It never goes through boot.tscn, so no consent
## form shows and no ad is requested. Tools only; every export preset leaves `tools/capture/` out.
##
## Still mode (`--out=<dir>`): the runner is held and `run_ticks` plays to each still tick (no frame
## per tick), the camera takes its key, and after SETTLE_FRAMES the frame is saved as
## `<dir>/<demo>_<shape>_t<tick>.png`. Then it quits.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1920x1080 --path . \
##     res://tools/capture/capture_director.tscn -- --demo=res://tools/capture/demos/<name>.tres \
##     --out=<dir> [--shape=tall]
## Movie mode (no `--out`, under Godot's Movie Maker, row V2's capture-video.sh): the runner ticks
## on the fixed frame delta, so at 30 fps one tick is exactly two frames, never the clock; the
## camera follows the keys at the tick plus the runner's alpha, and the run quits after `end_tick`.
## `--shape=wide|tall` overrides the script's shape (the zooms and the expected frame size).
## Row V1: the script's orders are played by a DemoPlayer, and its cards are drawn as lower thirds
## (a scrim, an accent bar, the title in Roboto Condensed and the line in Inter). Row V3: the
## script's video cards (the wordmark, the title, the tagline, the end card, the captions) are drawn
## by a CardLayer above them.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const DEMO_ARG: String = "--demo="
const OUT_ARG: String = "--out="
const SHAPE_ARG: String = "--shape="
## Frames between aiming the camera and saving a still (the view settles: sprites, the clamp).
const SETTLE_FRAMES: int = 10
## Ticks still mode plays per frame on the way to a still, so the window stays responsive.
const TICKS_PER_FRAME: int = 60
const FONT_TITLE: String = "res://assets/art/fonts/roboto-condensed/RobotoCondensed-Bold.ttf"
const FONT_LINE: String = "res://assets/art/fonts/inter/Inter-Regular.ttf"
const INK: Color = Color8(240, 238, 232)
const SCRIM: Color = Color(0.05, 0.06, 0.08, 0.72)
## A lower third's height and type sizes, as shares of the frame's short side.
const CARD_HEIGHT: float = 0.14
const TITLE_SIZE: float = 0.042
const LINE_SIZE: float = 0.024

var demo: DemoScript
var shape: StringName = DemoScript.SHAPE_WIDE
var out_dir: String = ""

var _main: Node
var _runner: MatchRunner
var _camera: RtsCamera
var _still: int = 0
var _wait: int = 0
var _player: DemoPlayer
var _overlay: CanvasLayer
var _shown: Array[DemoCard] = []
var _video_cards: CardLayer


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		# The scene scan instantiates every scene headless; nothing can be drawn there.
		print("capture_director: needs a display (xvfb-run, see the header)")
		set_process(false)
		return
	var args: Dictionary = parse_args(OS.get_cmdline_user_args())
	if not args["error"].is_empty():
		_fail(args["error"])
		return
	var loaded: Dictionary = DemoScript.load_script(args["demo"])
	demo = loaded["demo"]
	if demo == null:
		_fail("cannot play %s: %s" % [args["demo"], "; ".join(loaded["problems"])])
		return
	shape = args["shape"] if not String(args["shape"]).is_empty() else demo.shape
	out_dir = args["out"]
	if out_dir.is_empty() and Engine.get_write_movie_path().is_empty():
		print("capture_director: no --out and no --write-movie: a live preview, ticks on the clock")
	_check_size()
	_main = build_match(demo)
	add_child(_main)
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_camera = _main.get_node("Camera") as RtsCamera
	apply_view(_main, demo)
	_runner.paused = not out_dir.is_empty()  # Still mode plays with run_ticks only.
	_player = DemoPlayer.new()
	_player.attach(demo, _runner)
	_overlay = CanvasLayer.new()
	_overlay.layer = 50
	add_child(_overlay)
	_video_cards = CardLayer.new()
	add_child(_video_cards)
	_aim(0.0)
	_show_cards(0)


func _process(_delta: float) -> void:
	if _runner == null or _runner.world == null:
		return
	if out_dir.is_empty():
		_movie_frame()
	else:
		_still_frame()


## The main scene with the script's match set on its runner, not yet in the tree (the runner starts
## in `_ready`).
static func build_match(script: DemoScript) -> Node:
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	runner.scenario = script.scenario
	runner.match_seed = script.match_seed
	var seats: Array[AiDef] = []
	for seat: Resource in script.seats:
		seats.append(seat as AiDef)
	runner.opponents = seats
	runner.opponent_levels = [script.level, script.level]
	runner.first_opponent = 1  # Entry 0 plays player 1: the computer on both seats.
	runner.tick_mode = MatchRunner.TickMode.SYNC  # The director reads the world between frames.
	return main


## The view flags of `script` on a main scene in the tree.
static func apply_view(main: Node, script: DemoScript) -> void:
	(main.get_node("FogLayer") as CanvasItem).visible = script.show_fog
	(main.get_node("Hud") as CanvasLayer).visible = script.show_hud
	if script.reveal_enemies:
		_reveal(main)


## `--demo=` (required), `--out=` and `--shape=`: a Dictionary with "demo", "out", "shape" and
## "error" (empty when the arguments are fine).
static func parse_args(args: PackedStringArray) -> Dictionary:
	var parsed: Dictionary = {"demo": "", "out": "", "shape": "", "error": ""}
	for arg: String in args:
		if arg.begins_with(DEMO_ARG):
			parsed["demo"] = arg.trim_prefix(DEMO_ARG)
		elif arg.begins_with(OUT_ARG):
			parsed["out"] = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(SHAPE_ARG):
			parsed["shape"] = StringName(arg.trim_prefix(SHAPE_ARG))
		else:
			parsed["error"] = "unknown argument %s" % arg
	if String(parsed["demo"]).is_empty():
		parsed["error"] = "pass --demo=res://tools/capture/demos/<name>.tres after --"
	elif not String(parsed["shape"]).is_empty() and not DemoScript.SIZES.has(parsed["shape"]):
		parsed["error"] = "--shape must be wide or tall"
	return parsed


## The PNG name of the still at `tick`.
static func still_name(script: DemoScript, in_shape: StringName, tick: int) -> String:
	var stem: String = script.resource_path.get_file().get_basename()
	return "%s_%s_t%d.png" % [stem, in_shape, tick]


static func _reveal(node: Node) -> void:
	if "reveal_enemies" in node:
		node.set("reveal_enemies", true)
	for child: Node in node.get_children():
		_reveal(child)


func _movie_frame() -> void:
	var world: World = _runner.world
	_aim(float(world.tick) + _runner.alpha())
	_show_cards(world.tick)
	if world.tick >= demo.end_tick:
		print("capture_director: end at tick %d, hash %d" % [world.tick, _runner.last_hash])
		get_tree().quit()


func _still_frame() -> void:
	if _still >= demo.stills.size():
		print("capture_director: %d stills, hash %d" % [demo.stills.size(), _runner.last_hash])
		get_tree().quit()
		return
	var target: int = demo.stills[_still]
	var world: World = _runner.world
	if world.tick < target:
		_runner.run_ticks(mini(TICKS_PER_FRAME, target - world.tick))
		return
	if _wait == 0:
		_aim(float(target))
		_show_cards(target)
	_wait += 1
	if _wait < SETTLE_FRAMES:
		return
	var path: String = out_dir.path_join(still_name(demo, shape, target))
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	print("capture_director: %s at tick %d (%d)" % [path, world.tick, error])
	_wait = 0
	_still += 1


func _aim(tick: float) -> void:
	var view: Dictionary = demo.camera_at(tick, shape)
	var zoom: float = view["zoom"]
	_camera.zoom = Vector2(zoom, zoom)
	_camera.centre_on(view["centre"])


## A window whose aspect is not the shape's is said once; the frames are still written.
func _check_size() -> void:
	var want: Vector2i = DemoScript.SIZES[shape]
	var have: Vector2i = get_viewport().get_visible_rect().size
	if (want.x > want.y) != (have.x > have.y):
		print("capture_director: the window is %s, the %s shape wants %s" % [have, shape, want])


func _fail(message: String) -> void:
	push_error("capture_director: " + message)
	set_process(false)
	get_tree().quit(1)


## Draws the cards of `tick` when they differ from the ones shown.
func _show_cards(tick: int) -> void:
	_video_cards.show_at(demo.video_cards, tick, get_viewport().get_visible_rect().size)
	var due: Array[DemoCard] = demo.cards_at(tick)
	if due == _shown:
		return
	_shown = due
	for child: Node in _overlay.get_children():
		child.queue_free()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var short: float = minf(size.x, size.y)
	var height: float = short * CARD_HEIGHT
	var top: float = size.y - height
	for card: DemoCard in due:
		_rect(Vector2(0.0, top), Vector2(size.x, height), SCRIM)
		_rect(
			Vector2(short * 0.04, top + height * 0.2),
			Vector2(short * 0.006, height * 0.6),
			card.accent
		)
		var x: float = short * 0.065
		_label(
			card.title, FONT_TITLE, short * TITLE_SIZE, card.accent, Vector2(x, top + height * 0.12)
		)
		_label(card.line, FONT_LINE, short * LINE_SIZE, INK, Vector2(x, top + height * 0.55))
		top -= height  # A second card at once stands above the first.


func _rect(at: Vector2, size: Vector2, color: Color) -> void:
	var rect: ColorRect = ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	_overlay.add_child(rect)


func _label(text: String, font: String, px: float, color: Color, at: Vector2) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", load(font) as Font)
	label.add_theme_font_size_override("font_size", roundi(px))
	label.add_theme_color_override("font_color", color)
	label.position = at
	_overlay.add_child(label)
