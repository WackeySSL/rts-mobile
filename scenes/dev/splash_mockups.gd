extends Control
## Developer tool (lane s17, proof branch only): mock-ups of the splash options of
## `docs/plans/2026-11-29-intro-and-video.md`, section 0. Not part of the game.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
##     res://scenes/dev/splash_mockups.tscn -- --out=<dir> --render=<k-keyart-render.png>
## and again at 720x1280. `--render` is the square game render of `intro_storyboard --shape=key`.
## Key art is laid out with Cover (the boot splash's stretch mode 4), so the same picture fills
## every aspect; the title, the bar and the brand stay inside the centre safe square.

const FIGMA_ART: String = "res://assets/art/backdrops/menu_wide.png"
const WORDMARK: String = "res://assets/art/brand/appcode_wordmark_white.svg"
const LAYER_DIR: String = "res://assets/art/svg/intro/"
const TANK_LAYERS: Array[String] = [
	"shadow",
	"underlay",
	"track_far",
	"cleats_far",
	"hull",
	"track_near",
	"cleats_near",
	"hull_deck",
	"turret",
	"gun",
	"rim_light",
]
const UNIT_HULL: String = "res://assets/art/iso/fossil/veh/heavy_tank_hull_d%02d.svg"
const UNIT_DIR: int = 4
const FONT_TITLE: String = "res://assets/art/fonts/roboto-condensed/RobotoCondensed-Bold.ttf"
const FONT_BODY: String = "res://assets/art/fonts/inter/Inter-Regular.ttf"
const BG: Color = Color(0.0235294, 0.0313726, 0.0470588, 1)
const INK: Color = Color8(240, 238, 232)
const ORANGE: Color = Color8(232, 132, 52)
const CYAN: Color = Color8(64, 196, 222)
const SETTLE: int = 6

var _out: String = ""
var _render: Texture2D
var _jobs: Array[Dictionary] = []
var _frames: int = 0
## `--fit=width`: the boot splash's Keep Width (mode 2): the art's width fills the window; in
## landscape that crops top and bottom like Cover, in portrait the whole width shows, with the
## splash colour above and below and the art's edges faded into it.
var _fit_width: bool = false


func _ready() -> void:
	var render_path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--fit=width":
			_fit_width = true
		elif arg.begins_with("--render="):
			render_path = arg.trim_prefix("--render=")
	if _out.is_empty():
		print("splash_mockups: pass --out=<dir> after --")
		set_process(false)
		return
	if not render_path.is_empty():
		_render = ImageTexture.create_from_image(Image.load_from_file(render_path))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var tag: String = "tall" if _size().y > _size().x else "wide"
	var figma: Texture2D = load(FIGMA_ART) as Texture2D
	if _render != null:
		_jobs.append({"file": "s-a1-keyart-render-%s" % tag, "art": _render, "kind": "a", "p": 0.6})
	_jobs.append({"file": "s-a2-keyart-figma-%s" % tag, "art": figma, "kind": "a", "p": 0.6})
	for p: float in [0.15, 0.55, 0.95]:
		_jobs.append(
			{"file": "s-b-anim-%s-%02d" % [tag, int(p * 100)], "art": null, "kind": "b", "p": p}
		)
	for p: float in [0.0, 0.3, 0.85]:
		_jobs.append(
			{"file": "s-c-hybrid-%s-%02d" % [tag, int(p * 100)], "art": figma, "kind": "c", "p": p}
		)


func _process(_delta: float) -> void:
	if _jobs.is_empty():
		return
	if _frames == 0:
		_build(_jobs[0])
	_frames += 1
	if _frames < SETTLE:
		return
	var job: Dictionary = _jobs.pop_front()
	var path: String = _out.path_join("%s.png" % job["file"])
	get_viewport().get_texture().get_image().save_png(path)
	print("splash_mockups: %s" % path)
	_frames = 0
	if _jobs.is_empty():
		get_tree().quit()


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


## The centre square every aspect keeps under Cover: side = the short side of the window.
func _safe() -> Rect2:
	var size: Vector2 = _size()
	var side: float = minf(size.x, size.y)
	return Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))


func _build(job: Dictionary) -> void:
	for child: Node in get_children():
		child.queue_free()
	var size: Vector2 = _size()
	_rect(Vector2.ZERO, size, BG)
	var p: float = float(job["p"])
	match String(job["kind"]):
		"a":
			_cover(job["art"] as Texture2D, Vector2.ZERO)
			_shade(size)
			_title(size, true)
			_bar(size, p, false)
		"b":
			_title(size, false)
			_track_and_tank(size, p)
		"c":
			# A slow drift: the art slides 2 % of the width over the load.
			_cover(job["art"] as Texture2D, Vector2(-0.02 * size.x * p, 0))
			_shade(size)
			_title(size, true)
			_bar(size, p, true)


func _rect(pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.position = pos
	rect.size = size
	rect.color = color
	add_child(rect)
	return rect


func _cover(art: Texture2D, shift: Vector2) -> void:
	var rect: TextureRect = TextureRect.new()
	rect.texture = art
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var size: Vector2 = _size() * 1.04
	if _fit_width and _size().y > _size().x:
		var side: float = _size().x * 1.04
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		size = Vector2(side, side * float(art.get_height()) / float(art.get_width()))
	rect.position = (_size() - size) * 0.5 + shift
	rect.size = size
	add_child(rect)
	if _fit_width and _size().y > _size().x:
		_fade(rect.position.y, size.y)


## Fades the art's top and bottom edge into the splash colour (portrait with Keep Width).
func _fade(top: float, height: float) -> void:
	var band: float = height * 0.18
	for edge: int in 2:
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, BG if edge == 0 else Color(BG, 0.0))
		gradient.set_color(1, Color(BG, 0.0) if edge == 0 else BG)
		var texture: GradientTexture2D = GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = Vector2(0, 0)
		texture.fill_to = Vector2(0, 1)
		var rect: TextureRect = TextureRect.new()
		rect.texture = texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.size = Vector2(_size().x, band)
		rect.position = Vector2(0, top - 1 if edge == 0 else top + height - band + 1)
		add_child(rect)


## Darkens the top and the foot so the title and the bar read on any art.
func _shade(size: Vector2) -> void:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(BG, 0.15))
	gradient.set_color(1, Color(BG, 0.85))
	gradient.add_point(0.45, Color(BG, 0.35))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = size
	add_child(rect)


func _label(text: String, font: String, px: int, color: Color, pos: Vector2, width: float) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", load(font) as Font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = pos
	label.size = Vector2(width, 0)
	add_child(label)


func _title(size: Vector2, tagline: bool) -> void:
	var safe: Rect2 = _safe()
	var y: float = safe.position.y + safe.size.y * 0.30
	_label(
		"TREADLINE",
		FONT_TITLE,
		int(safe.size.x * 0.14),
		INK,
		Vector2(safe.position.x, y),
		safe.size.x
	)
	if tagline:
		_label(
			"Oil and gas against wind and sun.",
			FONT_BODY,
			int(safe.size.x * 0.035),
			INK,
			Vector2(safe.position.x, y + safe.size.x * 0.19),
			safe.size.x
		)
	var mark: TextureRect = TextureRect.new()
	mark.texture = load(WORDMARK) as Texture2D
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var w: float = safe.size.x * 0.18
	mark.size = Vector2(w, w * 0.2)
	mark.position = Vector2(size.x * 0.5 - w * 0.5, safe.end.y - safe.size.y * 0.08)
	add_child(mark)


## The loading bar in the safe square. With `tank`, the bar is a track and a tank drives at its
## head (option C): the tank's place is the load's progress, so it never runs ahead of loading.
func _bar(_size_unused: Vector2, p: float, tank: bool) -> void:
	var safe: Rect2 = _safe()
	var w: float = safe.size.x * 0.62
	var x: float = safe.position.x + (safe.size.x - w) * 0.5
	var y: float = safe.end.y - safe.size.y * 0.17
	_rect(Vector2(x, y), Vector2(w, 4), Color(INK, 0.22))
	var fill: Color = ORANGE.lerp(CYAN, p)
	_rect(Vector2(x, y), Vector2(w * p, 4), fill)
	if tank:
		for i: int in int(w * p / 14.0):
			_rect(Vector2(x + i * 14.0, y + 8), Vector2(7, 3), Color(INK, 0.35))
		# The artgen SVGs are kept raw (importer "keep"): rasterise the hull here.
		var image: Image = Image.new()
		var svg: String = FileAccess.get_file_as_string(UNIT_HULL % UNIT_DIR)
		# The bake swaps the sentinel team triad for the player's; here: Ironward orange.
		svg = svg.replace("#F07AF0", "#F2A15E").replace("#D234D2", "#E88434")
		svg = svg.replace("#9A1F9A", "#A85A1E")
		image.load_svg_from_string(svg, 2.0)
		var rect: TextureRect = TextureRect.new()
		rect.texture = ImageTexture.create_from_image(image)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var side: float = safe.size.x * 0.16
		rect.size = Vector2(side, side * 104.0 / 166.0)
		rect.position = Vector2(x + w * p - side * 0.5, y + 2 - rect.size.y * 0.85)
		add_child(rect)


## Option B: no art; the icon's own tank (the layered intro art) drives along a track line that is
## the loading bar, on the splash colour.
func _track_and_tank(_size_unused: Vector2, p: float) -> void:
	var safe: Rect2 = _safe()
	var w: float = safe.size.x * 0.8
	var x: float = safe.position.x + (safe.size.x - w) * 0.5
	var y: float = safe.position.y + safe.size.y * 0.78
	_rect(Vector2(x, y), Vector2(w, 3), Color(INK, 0.18))
	for i: int in int(w * p / 16.0):
		_rect(Vector2(x + i * 16.0, y - 1), Vector2(9, 5), ORANGE.lerp(CYAN, float(i) * 16.0 / w))
	var side: float = safe.size.x * 0.34
	var box: Control = Control.new()
	box.size = Vector2(side, side)
	box.position = Vector2(x + w * p - side * 0.5, y - side * 0.78)
	add_child(box)
	for stem: String in TANK_LAYERS:
		var rect: TextureRect = TextureRect.new()
		rect.texture = load(LAYER_DIR + stem + ".svg") as Texture2D
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.size = box.size
		box.add_child(rect)
