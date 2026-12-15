extends SceneTree
## The render test of the FX uber material (ADR 0059 section 8, plan row P770): `fx_uber.gdshader`
## on a real renderer. CI only, through scripts/ci/run-render-tests.sh, under xvfb-run with the
## Compatibility renderer (`--rendering-driver opengl3`) on the runner's Mesa.
##
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 \
##        --rendering-method gl_compatibility -s res://tests/render/render_fx_passthrough.gd
## Two kinds of case, all drawn over an opaque backdrop into a 16 x 16 viewport:
##  - passthrough (`use_code` off): the material must give exactly the plain draw (no material), 0
##    of 255 in every channel, for modulates with several alphas. This is the proof that wiring the
##    material in changes no pixel.
##  - coded modes: the GPU must equal `FxShade` (the twin) blended over the backdrop, at most 1/255
##    a channel. The procedural modes (probe, flame, glow, jet; P771) read their local UV from
##    FxUvCell's cell, with `data/life_settings.tres` as the look: texel for texel (exact, at most
##    1/255) and, as the game draws it, inset and linearly filtered (a smooth mode at most 2/255).
## Prints one `render_fx_passthrough:` line per case and a last line
## `render_fx_passthrough: OK <n> cases` or `FAIL`; the exit code is 0 only on OK.
## A plain script and no GdUnitTestSuite on purpose, like render_team_recolour.gd.

const SIDE: int = 16
const BACKDROP: Color = Color8(77, 128, 179)
const PASS_MODULATES: Array[Color] = [
	Color(1.0, 1.0, 1.0, 1.0),
	Color(0.5, 0.8, 0.3, 0.6),
	Color(1.0, 1.0, 1.0, 0.25),
	Color(0.2, 0.4, 1.0, 1.0),
]
## Mode, age byte-exact as 0..1, seed byte, alpha, match ms.
const CODED: Array[Array] = [
	[0, 0.0, 0, 1.0, 0.0],
	[1, 0.0, 0, 0.5, 0.0],
	[2, 0.0, 0, 0.7, 0.0],
]
## The procedural modes, each texel of the UV cell read exactly (a PSIDE square quad, nearest, the
## cell 1:1): mode, age, seed byte, alpha, match ms. The twin is given the texel's own local UV, so
## what is compared is the maths: the noise fetches, the ramp, the shapes.
const PROCEDURAL: Array[Array] = [
	[3, 0.0, 40, 1.0, 0.0],
	[3, 64.0 / 255.0, 77, 0.8, 1000.0],
	[4, 0.0, 0, 1.0, 0.0],
	[4, 0.25, 77, 0.8, 1337.0],
	[4, 0.6, 201, 1.0, 54321.0],
	[4, 0.1, 9, 0.5, 600123.0],
	[4, 0.8, 255, 1.0, 299999.0],
	[6, 0.0, 77, 1.0, 1280001.0],
	[5, 0.0, 0, 1.0, 0.0],
	[5, 0.5, 3, 0.6, 999.0],
	[6, 0.0, 5, 1.0, 0.0],
	[6, 0.3, 140, 0.9, 7777.0],
	[8, 0.0, 0, 1.0, 0.0],
	[8, 0.5, 77, 0.9, 1337.0],
	[8, 0.9, 201, 1.0, 54321.0],
]
## The game's path (the cell inset by half a texel and filtered linearly, over a quad that is not
## the cell's size): the GPU's own filter has 8 bits, so its local UV is the twin's within about
## 1/255 of the quad and a smooth mode follows within MAX_FILTERED_DIFF (a flame's and a fireball's
## edges are steeper than that, so they are compared on the exact path above).
const FILTERED: Array[Array] = [
	[3, 0.0, 40, 1.0, 0.0],
	[3, 0.0, 130, 0.9, 2000.0],
	[5, 0.0, 0, 1.0, 0.0],
	[5, 0.5, 3, 0.6, 999.0],
]
const FILTERED_SIDE: int = 32
const MAX_FILTERED_DIFF: int = 2
const PSIDE: int = 64
const LOOK: LifeSettings = preload("res://data/life_settings.tres")
const MAX_CODED_DIFF: int = 1

var _cases: int = 0
var _failed: int = 0
var _texture: ImageTexture = null
var _image: Image = null
var _uv_texture: ImageTexture = null


## A Node2D that draws the 16 x 16 texture in one colour (which becomes the vertex colour).
class Quad:
	extends Node2D
	var texture: Texture2D
	var tint: Color
	var side: int = 16
	var region: Rect2 = Rect2()  ## Empty: the whole texture.

	func _draw() -> void:
		if region.size == Vector2.ZERO:
			draw_texture_rect(texture, Rect2(0, 0, side, side), false, tint)
		else:
			draw_texture_rect_region(texture, Rect2(0, 0, side, side), region, tint)


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		_fail("no renderer: the display server is headless (run under xvfb-run)")
		_finish()
		return
	print(
		(
			"render_fx_passthrough: renderer %s, %s"
			% [
				RenderingServer.get_current_rendering_driver_name(),
				RenderingServer.get_video_adapter_name()
			]
		)
	)
	_make_texture()
	for modulate: Color in PASS_MODULATES:
		var plain: Image = await _render(modulate, null)
		var pass_material: ShaderMaterial = FxUber.make_material()
		pass_material.set_shader_parameter(&"use_code", false)
		var uber: Image = await _render(modulate, pass_material)
		_compare("passthrough %s" % modulate.to_html(), uber, plain, 0)
	for row: Array in CODED:
		var code: Color = FxShade.encode(row[0], row[1], row[2], row[3])
		var material: ShaderMaterial = FxUber.make_material()
		material.set_shader_parameter(&"now_ms", row[4])
		var got: Image = await _render(code, material)
		_compare("mode %d seed %d" % [row[0], row[2]], got, _twin(code, row[4]), MAX_CODED_DIFF)
	_uv_texture = ImageTexture.create_from_image(FxUvCell.image())
	for row: Array in PROCEDURAL:
		var code: Color = FxShade.encode(row[0], row[1], row[2], row[3])
		var material: ShaderMaterial = FxUber.make_material(LOOK)
		material.set_shader_parameter(&"now_ms", row[4])
		var got: Image = await _render(code, material, PSIDE, true)
		var label: String = "exact mode %d seed %d ms %d" % [row[0], row[2], row[4]]
		_compare(label, got, _twin(code, row[4], PSIDE, true), MAX_CODED_DIFF)
	for row: Array in FILTERED:
		var code: Color = FxShade.encode(row[0], row[1], row[2], row[3])
		var material: ShaderMaterial = FxUber.make_material(LOOK)
		material.set_shader_parameter(&"now_ms", row[4])
		var got: Image = await _render(code, material, FILTERED_SIDE, false)
		var label: String = "filtered mode %d seed %d ms %d" % [row[0], row[2], row[4]]
		_compare(label, got, _twin(code, row[4], FILTERED_SIDE, false), MAX_FILTERED_DIFF)
	_finish()


func _make_texture() -> void:
	_image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y: int in SIDE:
		for x: int in SIDE:
			_image.set_pixel(x, y, Color8(x * 16, y * 16, 128, 40 + (x + y) * 7))
	_texture = ImageTexture.create_from_image(_image)


## One render of the quad in `tint` over the backdrop, with `material` or none.
func _render(tint: Color, material: Material, side: int = SIDE, exact: bool = false) -> Image:
	var port: SubViewport = SubViewport.new()
	port.size = Vector2i(side, side)
	port.transparent_bg = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var back: ColorRect = ColorRect.new()
	back.color = BACKDROP
	back.size = Vector2(side, side)
	port.add_child(back)
	var quad: Quad = Quad.new()
	quad.texture = _texture
	quad.tint = tint
	quad.side = side
	quad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if side != SIDE:  # A procedural quad: the UV cell, inset by half a texel, filtered linearly.
		quad.texture = _uv_texture
		quad.region = FxUvCell.inset(Rect2(0, 0, FxUvCell.SIDE, FxUvCell.SIDE))
		quad.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if exact:  # The cell itself, texel for texel.
			quad.region = Rect2(0, 0, FxUvCell.SIDE, FxUvCell.SIDE)
			quad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	quad.material = material
	port.add_child(quad)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = port.get_texture().get_image()
	port.queue_free()
	image.convert(Image.FORMAT_RGBA8)
	return image


## What the twin says the render must be: its premultiplied colour over the backdrop.
func _twin(code: Color, now_ms: float, side: int = SIDE, exact: bool = false) -> Image:
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var uv: Vector2 = Vector2((x + 0.5) / side, (y + 0.5) / side)
			var texel: Color = _image.get_pixel(x, y) if side == SIDE else Color.BLACK
			var src: Color = FxShade.shade(code, texel, uv, now_ms, LOOK)
			if exact:
				var luv: Vector2 = Vector2(FxUvCell.byte_of(x), FxUvCell.byte_of(y)) / 255.0
				src = FxShade.shade_local(code, texel, luv, now_ms, LOOK)
			var keep: float = 1.0 - src.a
			image.set_pixel(
				x,
				y,
				Color(
					src.r + BACKDROP.r * keep,
					src.g + BACKDROP.g * keep,
					src.b + BACKDROP.b * keep,
					1.0
				)
			)
	return image


func _compare(label: String, got: Image, want: Image, allowed: int) -> void:
	_cases += 1
	if got == null or got.get_size() != want.get_size():
		_fail("%s: wrong size" % label)
		return
	var a: PackedByteArray = got.get_data()
	var b: PackedByteArray = want.get_data()
	var worst: int = 0
	var over: int = 0
	for i: int in len(a):
		var diff: int = absi(a[i] - b[i])
		worst = maxi(worst, diff)
		if diff > allowed:
			over += 1
	print(
		(
			"render_fx_passthrough: %s: max channel diff %d/255, %d bytes over %d"
			% [label, worst, over, allowed]
		)
	)
	if over > 0:
		_fail("%s: differs by %d/255 (allowed %d)" % [label, worst, allowed])


func _fail(message: String) -> void:
	_failed += 1
	printerr("render_fx_passthrough: FAIL ", message)


func _finish() -> void:
	if _failed == 0:
		print("render_fx_passthrough: OK %d cases" % _cases)
	else:
		print("render_fx_passthrough: FAIL %d of %d cases" % [_failed, _cases])
	quit(0 if _failed == 0 else 1)
