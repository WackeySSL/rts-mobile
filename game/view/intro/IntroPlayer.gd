class_name IntroPlayer
extends Control
## The boot intro (ADR 0043 section 2, ADR 0058 section 2, plan row SP2b): the key-art splash PNG
## as the first frame, laid out with the engine's Cover maths so the hand-over from the boot splash
## is invisible. While the loads and the consent run, the picture drifts slowly, the flares flicker
## and the bar over the baked track fills with the real progress, its percentage above it (P898:
## the shown value never runs ahead of the real one, takes at least `bar_min_fill_ms` from 0 to 100
## % and holds full for `bar_hold_ms`, so a fast load still shows the bar run); then the menu fades
## in over it. The bar shows the loads alone: a consent form that must show waits until the bar is
## full (`holds_form`, row 275), and the menu waits for its answer. The engine boot before the
## first frame shows the boot PNG with the empty track: nothing can move then, except on the web,
## where the page shows the download on the bar (row 248, `web_shell_share`) and the intro's bar
## goes on from there, standing in for the page's from its first frame. Every number is in
## `data/intro_settings.tres`. The clock, the loader, the consent call, the reduced switch and the
## log line are fields a test replaces. `step()` runs from `_process`; a test calls it itself. The
## title and the wordmark are part of the picture, so they add no time.

signal finished(menu: Node)

enum Phase { DRIVE, SETTLED, OPEN, FADE, DONE }

## The perf APK (preset "Android perf" alone carries this custom feature) starts in the match scene
## as it always did, so the gate's path (pause menu, DEVELOPER MENU, Perf) stays.
const PERF_BOOT_FEATURE: String = "perf_boot"
const PERF_BOOT_SCENE: String = "res://scenes/main.tscn"
## The web build: its page shows the bar first (row 248); `SHELL_HAND_OVER_JS` removes the page's
## bar and percentage, a function the Web preset's `html/head_include` defines.
const WEB_FEATURE: String = "web"
const SHELL_HAND_OVER: String = "treadlineShellHandOver"
const SHELL_HAND_OVER_JS: String = "window.%s && window.%s()" % [SHELL_HAND_OVER, SHELL_HAND_OVER]


## Awaits the consent call away from the player, so a player freed meanwhile is never resumed.
class ConsentWait:
	extends RefCounted
	var done: bool = false

	func run(call: Callable) -> void:
		if call.is_valid():
			await call.call()
		done = true


@export var settings: IntroSettings = preload("res://data/intro_settings.tres")
var clock: Callable = Time.get_ticks_msec
var loader: IntroLoader = IntroLoader.new()
## Awaited while the intro plays; always finishes. Invalid means there is no ad service.
var consent: Callable = Callable()
## Reduced effects: a fade instead of the drive. `MenuFlow` sets it from the saved switch before
## this node's `_ready` (the view reads no `MenuPrefs`).
var reduced: bool = false
var log_line: Callable = print
## `has_feature` and `change_scene` are test seams of the perf APK's start (see PERF_BOOT_FEATURE).
var has_feature: Callable = OS.has_feature
var change_scene: Callable = _change_scene
## Where the menu is added; null is the tree's root (then it becomes the current scene).
var host: Node = null
## Starts the menu track with the loads (ADR 0058 section 9): its intro section plays under the
## splash and flows on into the menu, where `MenuRoot` asks for the same id, a no-op. Tests
## replace it.
var start_music: Callable = _start_menu_music
## Removes the web page's bar once the intro's own is on screen (row 248). Tests replace it.
var hand_over: Callable = _hand_over_shell

var phase: Phase = Phase.DRIVE
## The splash PNG, square, covering the screen as the engine's Cover stretch shows it.
var picture: TextureRect
## The bar's fill over the track baked into the picture; a child of the picture, in its px.
var bar_fill: ColorRect
## The fill's percentage ("42 %") above the bar; a child of the picture, in its px.
var bar_label: Label
## The fill as shown, 0..1: the real `progress()` capped by the time since the first frame.
var shown: float = 0.0
## One soft glow per flare point; children of the picture.
var flares: Array[TextureRect] = []

var _bg: ColorRect
var _t0: int = -1
var _exit_t0: int = 0
var _skipped: bool = false
var _wait: ConsentWait = ConsentWait.new()
var _blocker: Control = null
var _held: Array[Resource] = []
var _stacks: Array[MenuStack] = []
var _failed: bool = false
var _tapped_at: int = -1  ## The last tap or Back (ms of the clock), or -1.
var _full_at: int = -1  ## When `shown` reached 1 (ms of the clock), or -1.
var _menu: Control = null
## The picture's Cover scale and its resting place (the first frame's, the boot splash's).
var _fit: float = 1.0
var _origin: Vector2 = Vector2.ZERO
## How far the picture has drifted (PNG px) and the unit direction: along the axis where Cover
## leaves the picture larger than the screen, so no edge ever shows.
var _drift_px: float = 0.0
var _drift_dir: Vector2 = Vector2.LEFT
## Where the bar starts: the web page's share of the load (row 248), or 0 off the web.
var _from: float = 0.0
var _handed: bool = false


func _ready() -> void:
	if bool(has_feature.call(PERF_BOOT_FEATURE)):
		phase = Phase.DONE  # No intro, no input handling: the scene is leaving.
		set_process(false)
		change_scene.call(PERF_BOOT_SCENE)
		return
	if bool(has_feature.call(WEB_FEATURE)):
		_from = settings.web_shell_share
	if not consent.is_valid():
		var ads: Node = get_node_or_null("/root/AdService")
		if ads != null:
			consent = Callable(ads, "ensure_consent")
			ads.set(&"consent_form_held", holds_form)
	build()
	resized.connect(func() -> void: apply_layout(size, UiScale.safe_rect_base()))
	apply_layout(size, UiScale.safe_rect_base())
	begin()


func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)


func _process(_delta: float) -> void:
	step()


func _input(event: InputEvent) -> void:
	if phase == Phase.DONE:
		return
	var touch: bool = event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	var click: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if touch or click:
		skip()
		# While consent runs the tap goes on, so a consent form drawn above the intro gets it.
		if _wait.done:
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and phase != Phase.DONE:
		skip()  # ADR 0043 section 4: Back in the intro is a tap.


## Makes the nodes: the backdrop colour, the splash picture, the flare glows and the bar fill. The
## `load()` is synchronous on purpose: the first frame is the still picture, so the splash PNG must
## be there before it.
func build() -> void:
	_bg = ColorRect.new()
	_bg.color = settings.background
	add_child(_bg)
	picture = TextureRect.new()
	picture.texture = load(settings.keyart_splash_path) as Texture2D
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.size = Vector2.ONE * settings.keyart_side
	add_child(picture)
	var glow: Texture2D = _glow_texture()
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for point: Vector2 in settings.flare_points:
		var flare: TextureRect = TextureRect.new()
		flare.texture = glow
		flare.material = add
		flare.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		flare.size = Vector2.ONE * settings.flare_glow_px
		flare.position = point - flare.size / 2.0
		flare.modulate.a = 0.0  # The first frame is the PNG alone.
		picture.add_child(flare)
		flares.append(flare)
	bar_fill = ColorRect.new()
	bar_fill.color = settings.bar_from_color
	bar_fill.position = Vector2(settings.bar_rect.position)
	bar_fill.size = Vector2(0.0, settings.bar_rect.size.y)
	picture.add_child(bar_fill)
	bar_label = Label.new()
	var look: LabelSettings = LabelSettings.new()
	look.font_size = settings.bar_label_px
	look.font_color = settings.bar_label_color
	bar_label.label_settings = look
	bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bar_label.position = Vector2(settings.bar_label_rect.position)
	bar_label.size = Vector2(settings.bar_label_rect.size)
	bar_label.visible = false  # Until the theme gives it its face (`_dress_label`).
	picture.add_child(bar_label)
	_fill_bar(0.0)  # "0 %" as soon as it shows.
	var parts: Array[Control] = [_bg, picture, bar_fill, bar_label]
	parts.append_array(flares)
	for part: Control in parts:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _glow_texture() -> Texture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, settings.flare_color)
	gradient.set_color(1, Color(settings.flare_color, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Starts the loads and the consent. The first `step` is the first frame (time 0).
func begin() -> void:
	for path: String in _paths():
		loader.request(path)
	if start_music.is_valid():
		start_music.call()
	_wait.run(consent)


func _start_menu_music() -> void:
	var audio: Node = get_node_or_null("/root/AudioService")
	if audio != null:
		audio.call(&"play_music", &"menu")


## The still frame for a window of `area` px: the square picture scaled by long side / side and
## centred, as the engine's Cover stretch (boot_splash/stretch_mode 4) shows it, so the hand-over
## from the boot splash is invisible. `_safe` is kept for the signature; the bar and the text are in
## the picture, inside the square every aspect keeps.
func apply_layout(area: Vector2, _safe: Rect2) -> void:
	_fit = maxf(area.x, area.y) / float(settings.keyart_side)
	_origin = (area - Vector2.ONE * settings.keyart_side * _fit) / 2.0
	_bg.position = Vector2.ZERO
	_bg.size = area
	picture.scale = Vector2.ONE * _fit
	_drift_dir = Vector2.UP if area.x >= area.y else Vector2.LEFT
	_place_picture()


func _place_picture() -> void:
	picture.position = _origin + _drift_dir * _drift_px * _fit


## A tap or Back: the motion ends at once. Before loading is done that leaves the still frame and
## the filling bar; after it, the open-out starts without waiting for `min_ms`.
func skip() -> void:
	_skipped = true
	_tapped_at = int(clock.call())
	if phase == Phase.DRIVE:
		_settle()


func consent_done() -> bool:
	return _wait.done


## Whether a consent form that is ready to show must still wait: until the bar has been full for
## `bar_hold_ms` and the last tap is `form_quiet_ms` old. AdService asks only then, once a frame,
## so the first no is the moment the form opens: the picture behind it stops there. A tap does not
## shorten the wait and keeps the form away a little longer, so no form opens under the finger. A
## player out of the tree, or done, holds nothing.
func holds_form() -> bool:
	if phase == Phase.DONE or not is_inside_tree():
		return false
	var now: int = int(clock.call())
	if not _bar_held(now) or (_tapped_at >= 0 and now - _tapped_at < settings.form_quiet_ms):
		return true
	if phase == Phase.DRIVE:
		_settle()
	return false


## The bar has been full for `bar_hold_ms`.
func _bar_held(now: int) -> bool:
	return _full_at >= 0 and now - _full_at >= settings.bar_hold_ms


## The motion stops where it is (the picture holds its drift, the flares go still): a snap back
## would be a jump. The bar keeps filling.
func _settle() -> void:
	phase = Phase.SETTLED
	for flare: TextureRect in flares:
		flare.modulate.a = 0.0


func step() -> void:
	if phase == Phase.DONE:
		return
	var now: int = int(clock.call())
	if _t0 < 0:
		_t0 = now
	var t: int = now - _t0
	if phase == Phase.OPEN or phase == Phase.FADE:
		_advance_exit(now)
		return
	if phase == Phase.DRIVE and t >= settings.max_ms:
		_settle()
	shown = shown_at(progress(), t, settings.bar_min_fill_ms)
	if shown >= 1.0 and _full_at < 0:
		_full_at = now
	if not _failed and is_loaded() and (_skipped or (_bar_held(now) and t >= settings.min_ms)):
		_begin_exit(now)
		return
	if phase == Phase.DRIVE and not reduced:
		_drive(t)
	# Off the web not on the first frame: it is the boot PNG alone, with no "0 %" over it. On the
	# web the page's percentage stood there, so the intro's shows at once if the theme is in.
	if t > 0 or _from > 0.0:
		_dress_label()
	_fill_bar(shown)
	# The intro's bar is drawn from this frame on, where the page's was and as the picture drifts:
	# the page's bar and percentage go in the same paint.
	_hand_over()


## Shows the percentage in the theme's face once the theme has loaded (the threaded load holds it
## in the cache, so `load` only fetches it); until then the bar fills without its number. Never on
## the first frame (`step`): on the web the theme may already be cached there.
func _dress_label() -> void:
	if bar_label.visible or loader.state(settings.ui_theme_path) != IntroLoader.State.LOADED:
		return
	var ui: Theme = load(settings.ui_theme_path) as Theme
	if ui == null:
		return
	bar_label.label_settings.font = ui.get_font(&"font", settings.bar_label_type)
	bar_label.visible = true


## The fill shown `t` ms after the first frame for the real progress `real`: never ahead of it,
## and at most `t / min_fill_ms`, so 0 to 1 takes at least `min_fill_ms`.
static func shown_at(real: float, t: int, min_fill_ms: int) -> float:
	if min_fill_ms <= 0:
		return real
	return minf(real, float(t) / float(min_fill_ms))


## Every load and the consent are done (a failed load counts so the intro never hangs on it).
func is_loaded() -> bool:
	if not _wait.done:
		return false
	for path: String in _paths():
		if loader.state(path) == IntroLoader.State.LOADING:
			return false
	return true


## 0..1 over every load. The consent has no share: its form waits for a full bar.
func progress() -> float:
	var total: float = 0.0
	var paths: Array[String] = _paths()
	for path: String in paths:
		var done: bool = loader.state(path) != IntroLoader.State.LOADING
		total += 1.0 if done else loader.progress(path)
	return minf(1.0, total / float(paths.size()))


func _paths() -> Array[String]:
	var found: Array[String] = [settings.menu_path]
	for path: String in settings.load_paths:
		found.append(path)
	return found


## The bar's fill over the baked track for the intro's share `p` (from where the web page left
## it, `_from`, to full), its colour from Ironward's orange to Facet's cyan, and its percentage
## (whole, rounded down, so 100 % only when full).
func _fill_bar(p: float) -> void:
	var q: float = _from + (1.0 - _from) * p
	bar_fill.size.x = float(settings.bar_rect.size.x) * q
	bar_fill.color = settings.bar_from_color.lerp(settings.bar_to_color, q)
	bar_label.text = "%d %%" % floori(q * 100.0 + 0.0001)


## Once, on the web only: the page's bar goes, the intro's stands in its place.
func _hand_over() -> void:
	if _handed or _from <= 0.0:
		return
	_handed = true
	hand_over.call()


func _hand_over_shell() -> void:
	if ClassDB.class_exists(&"JavaScriptBridge"):
		JavaScriptBridge.eval(SHELL_HAND_OVER_JS)


## The motion at `t` ms: the picture slides `drift_ratio` of its side over `max_ms` (eased, from
## the still frame's place), up in landscape and left in portrait, where Cover leaves room, and
## the flares flicker, each on its own phase.
func _drive(t: int) -> void:
	var p: float = clampf(float(t) / float(settings.max_ms), 0.0, 1.0)
	_drift_px = settings.drift_ratio * settings.keyart_side * ease(p, -1.6)
	_place_picture()
	for i: int in flares.size():
		var wave: float = sin(TAU * (float(t) / settings.flare_period_ms + i * 0.37))
		flares[i].modulate.a = settings.flare_depth * (0.5 + 0.5 * wave) * minf(1.0, t / 200.0)


func _begin_exit(now: int) -> void:
	_hand_over()  # A tap on the first frame exits before the bar is drawn.
	var scene: PackedScene = loader.take(settings.menu_path) as PackedScene
	if scene == null:
		_failed = true  # Said once; the still frame and the bar stay.
		log_line.call("boot_error: %s did not load" % settings.menu_path)
		_settle()
		return
	_exit_t0 = now
	_fill_bar(1.0)
	phase = Phase.FADE if reduced else Phase.OPEN
	for path: String in settings.load_paths:
		var extra: Resource = loader.take(path)
		if extra != null:
			_held.append(extra)  # Kept alive until the menu holds them.
	_menu = scene.instantiate() as Control
	_menu.modulate.a = 0.0
	# Every node gets the go-back request, so the menu's stacks ignore it until the hand-over.
	_stacks.clear()
	_find_stacks(_menu)
	for stack: MenuStack in _stacks:
		stack.back_enabled = false
	# No banner over the splash (B15, admob-policy: banners only in menus): the menu's bands ask for
	# theirs once the menu is fully shown.
	AdBannerBand.hold(_menu)
	var parent: Node = host if host != null else get_tree().root
	parent.add_child(_menu)
	# The faded menu must not take a touch before it is shown: a blocker stands above it.
	_blocker = Control.new()
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(_blocker)
	_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Every MenuStack under `node`, found by type: P524's main menu wraps menu.tscn.
func _find_stacks(node: Node) -> void:
	if node is MenuStack:
		_stacks.append(node as MenuStack)
	for child: Node in node.get_children():
		_find_stacks(child)


func _advance_exit(now: int) -> void:
	var span: int = settings.fade_ms if phase == Phase.FADE else settings.open_ms
	var p: float = clampf(float(now - _exit_t0) / maxf(1.0, float(span)), 0.0, 1.0)
	if phase == Phase.FADE:
		_menu.modulate.a = p
	else:
		# The open-out: the picture eases in a little while the menu, whose backdrop is the same
		# picture, fades in over it; the bar and the flares go first.
		picture.scale = Vector2.ONE * _fit * lerpf(1.0, settings.open_zoom, ease(p, 0.5))
		picture.position = (
			(size - picture.size * picture.scale.x) / 2.0 + _drift_dir * _drift_px * _fit
		)
		var fade: float = 1.0 - clampf(p / 0.4, 0.0, 1.0)
		bar_fill.modulate.a = fade
		bar_label.modulate.a = fade
		for flare: TextureRect in flares:
			flare.modulate.a *= fade
		_menu.modulate.a = clampf((p - 0.2) / 0.8, 0.0, 1.0)
	if p >= 1.0:
		_finish(now)


func _finish(now: int) -> void:
	phase = Phase.DONE
	_blocker.queue_free()
	for stack: MenuStack in _stacks:
		if is_instance_valid(stack):
			stack.back_enabled = true
	_held.clear()
	_menu.modulate.a = 1.0
	AdBannerBand.release(_menu)
	# One console line for the phone and the web console (plan row SP3): first frame to menu, and
	# engine start to the first frame, the time the boot splash stood (the clock's own zero).
	log_line.call("boot_ms=%d splash_first_frame_ms=%d" % [now - _t0, _t0])
	finished.emit(_menu)
	if host == null:
		get_tree().current_scene = _menu
		queue_free()
