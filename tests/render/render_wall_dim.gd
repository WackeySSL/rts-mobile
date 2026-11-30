extends SceneTree
## The render test of plan row P742 (ADR 0027 amendment P740): a lit relief piece drawn with the dim
## colour of `IsoAtlas.state_colour` against the dim copy `adjust_bcs` used to bake, on a real
## renderer. CI only, through scripts/ci/run-render-tests.sh, under xvfb-run with the Compatibility
## renderer.
##
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 \
##        --rendering-method gl_compatibility -s res://tests/render/render_wall_dim.gd
## Per kit piece (and a synthetic piece with every alpha) and fog shade: the lit texture drawn as a
## canvas item command with the colour `(k, k, k, 1)` over a flat ground must equal the same ground
## under the `adjust_bcs(1 - shade / 255)` copy drawn white: at most 1/255 a channel, alpha
## included. Prints one `render_wall_dim:` line per case and a last line
## `render_wall_dim: OK <n> cases` or `FAIL`; the exit code is 0 only on OK.
##
## A plain script and no GdUnitTestSuite on purpose, like render_team_recolour.gd. It names no
## class that needs the autoloads (`IsoAtlas.state_colour` is the colour `WallLayer` writes), so
## it runs with `-s`.

const DIR: String = "res://assets/art/terrain/"
const PIECES: Array[String] = [
	"rock_wall_face_s.png",
	"rock_wall_face_se.png",
	"rock_wall_face_sw.png",
	"rock_wall_ramp_high_ne_cheek.png",
	"rock_wall_ramp_high_ne_plain.png",
]
const SHADES: Array[int] = [70, 140, 200]
const GROUND: Color = Color(0.45, 0.38, 0.25, 1.0)
const MAX_DIFF: int = 1

var _cases: int = 0
var _failed: int = 0
var _canvas: Node2D


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	if DisplayServer.get_name() == "headless":
		_fail("no renderer: the display server is headless (run under xvfb-run)")
		_finish()
		return
	print(
		(
			"render_wall_dim: renderer %s, %s"
			% [
				RenderingServer.get_current_rendering_driver_name(),
				RenderingServer.get_video_adapter_name()
			]
		)
	)
	RenderingServer.set_default_clear_color(GROUND)
	_canvas = Node2D.new()
	root.add_child(_canvas)
	var images: Dictionary[String, Image] = {}
	for file: String in PIECES:
		var texture: Texture2D = load(DIR + file) as Texture2D
		var image: Image = texture.get_image() if texture != null else null
		if image == null or image.is_empty():
			_fail("missing piece " + file)
			continue
		image.convert(Image.FORMAT_RGBA8)
		images[file] = image
	images["synthetic"] = _synthetic()
	for name: String in images:
		await _case(name, images[name])
	_finish()


## 128 x 64 texels: red, green and blue ramps, alpha from 0 to 255 down the rows.
func _synthetic() -> Image:
	var image: Image = Image.create(128, 64, false, Image.FORMAT_RGBA8)
	for y: int in 64:
		for x: int in 128:
			image.set_pixel(x, y, Color8(x * 2, 255 - x * 2, (x * 7) % 256, y * 4 + 3))
	return image


## One frame: per shade the lit texture with the dim colour at the left, the dim copy at the right.
func _case(name: String, image: Image) -> void:
	var size: Vector2i = image.get_size()
	var lit: ImageTexture = ImageTexture.create_from_image(image)
	var items: Array[RID] = []
	var copies: Array[ImageTexture] = []
	for at: int in SHADES.size():
		var shade: int = SHADES[at]
		var dim: Image = image.duplicate()
		dim.adjust_bcs(1.0 - clampf(shade / 255.0, 0.0, 1.0), 1.0, 1.0)
		var copy: ImageTexture = ImageTexture.create_from_image(dim)
		copies.append(copy)
		var colour: Color = IsoAtlas.state_colour(true, shade)
		items.append(_draw(lit, Vector2(at * 2 * (size.x + 8), 0), colour))
		items.append(_draw(copy, Vector2((at * 2 + 1) * (size.x + 8), 0), Color.WHITE))
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGBA8)
	for at: int in SHADES.size():
		var label: String = "%s shade %d" % [name, SHADES[at]]
		_compare(label, frame, Vector2i(at * 2 * (size.x + 8), 0), size, size.x + 8)
	for item: RID in items:
		RenderingServer.free_rid(item)


func _draw(texture: Texture2D, at: Vector2, colour: Color) -> RID:
	var item: RID = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, _canvas.get_canvas_item())
	RenderingServer.canvas_item_set_transform(item, Transform2D(0.0, at))
	var rect: Rect2 = Rect2(Vector2.ZERO, texture.get_size())
	RenderingServer.canvas_item_add_texture_rect_region(
		item, rect, texture.get_rid(), rect, colour, false, false
	)
	return item


## The crop at `left` against the crop `step` px right of it.
func _compare(label: String, frame: Image, left: Vector2i, size: Vector2i, step: int) -> void:
	_cases += 1
	var a: PackedByteArray = frame.get_region(Rect2i(left, size)).get_data()
	var b: PackedByteArray = frame.get_region(Rect2i(left + Vector2i(step, 0), size)).get_data()
	var worst: int = 0
	var off: int = 0
	var moved: int = 0
	var ground: Color = GROUND
	for i: int in a.size():
		var diff: int = absi(a[i] - b[i])
		worst = maxi(worst, diff)
		off += 1 if diff > MAX_DIFF else 0
	for i: int in range(0, a.size(), 4):
		var differs: bool = (
			absi(a[i] - ground.r8) > 2
			or absi(a[i + 1] - ground.g8) > 2
			or absi(a[i + 2] - ground.b8) > 2
		)
		moved += 1 if differs else 0
	if moved == 0:
		_fail("%s: nothing drawn" % label)
		return
	if worst > MAX_DIFF:
		_fail("%s: %d channels differ, worst %d/255" % [label, off, worst])
		return
	print("render_wall_dim: ok %s (%d px drawn, worst %d/255)" % [label, moved, worst])


func _fail(text: String) -> void:
	_failed += 1
	print("render_wall_dim: FAIL " + text)


func _finish() -> void:
	if _failed == 0 and _cases > 0:
		print("render_wall_dim: OK %d cases" % _cases)
		quit(0)
	else:
		print("render_wall_dim: FAIL")
		quit(1)
