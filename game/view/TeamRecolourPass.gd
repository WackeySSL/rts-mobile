class_name TeamRecolourPass
extends RefCounted
## The GPU team recolour (ADR 0053 section 4, plan row P644a): one strip image in, one recoloured
## image out, per player, once at match start. `WorldSort` owns one and gives each result to
## `IsoAtlas` (P644a2). It is a RefCounted, not a node: it draws through the RenderingServer, and a
## node held outside the tree would be an orphan for the whole match. The strip goes through
## `team_recolour.gdshader` into a transparent, nearest-filtered viewport that is updated once,
## and is read back with `texture_2d_get`. The sorted world keeps no material afterwards.
##
## The viewport, its canvas and its one rect are made on the RenderingServer, not as nodes. A node
## draws on the next idle flush, which `force_draw` does not wait for: the first version of this
## pass (a SubViewport and a ColorRect) read back an empty image from `force_draw`, and only the
## awaited path worked. The server calls are immediate, so both paths work.
##
## Two ways to run it, and both finish before the caller can draw a frame that shows the strip:
##  - `recolour` is synchronous: `RenderingServer.force_draw` and the readback in the same call. It
##    blocks, so no frame in between can show the sentinel magenta. Proven on desktop with the
##    Compatibility renderer (the CI render test); not yet measured on Android or the web preview.
##  - `recolour_async` awaits `frame_post_draw` instead. It is the way if `force_draw` fails on a
##    device: the caller keeps the loading card up until the await returns.
## Under the dummy renderer (headless tests, the sim smoke) the pass does not run: `available` is
## false and both return a copy of the strip, still in the sentinel. If the readback fails on a
## device, both log `push_error` and return the twin's result (`TeamRecolour.recolour`).

const SHADER_PATH: String = "res://game/view/team_recolour.gdshader"
## A strip with a side of 1 comes back blank from the server's viewport (measured on Mesa), so a
## strip that thin goes to the twin. A real strip is a sheet's frames, hundreds of texels each way.
const MIN_SIDE: int = 2

## True when the last call came from the GPU, false when it was the dummy renderer's copy or the
## twin (a render test must see true: the fallback would otherwise pass on the twin alone).
var used_gpu: bool = false
var _shader: Shader = null


## One pass in flight: the server objects, and the resources that must outlive the draw.
class Job:
	extends RefCounted
	var viewport: RID
	var canvas: RID
	var item: RID
	var material: ShaderMaterial
	var strip_texture: ImageTexture

	func release() -> void:
		RenderingServer.free_rid(item)
		RenderingServer.free_rid(canvas)
		RenderingServer.free_rid(viewport)


## True when a renderer is there to draw the pass (false under the headless display server).
static func available() -> bool:
	return DisplayServer.get_name() != "headless"


## The recoloured copy of `strip`, synchronously.
func recolour(
	strip: Image, target_mid: Color, source_mid: Color = TeamRecolour.SENTINEL_MID
) -> Image:
	used_gpu = false
	var job: Job = _begin(strip, target_mid, source_mid)
	if job == null:
		return _fallback(strip, target_mid, source_mid)
	RenderingServer.force_draw(false)
	return _finish(job, strip, target_mid, source_mid)


## The same, awaited: the result arrives after the next frame has been drawn.
func recolour_async(
	strip: Image, target_mid: Color, source_mid: Color = TeamRecolour.SENTINEL_MID
) -> Image:
	used_gpu = false
	var job: Job = _begin(strip, target_mid, source_mid)
	if job == null:
		return _fallback(strip, target_mid, source_mid)
	await RenderingServer.frame_post_draw
	return _finish(job, strip, target_mid, source_mid)


func _begin(strip: Image, target_mid: Color, source_mid: Color) -> Job:
	if not available():
		return null
	if strip == null or strip.is_empty():
		push_error("TeamRecolourPass: the strip is empty")
		return null
	if mini(strip.get_width(), strip.get_height()) < MIN_SIDE:
		return null
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	var size: Vector2i = strip.get_size()
	var job: Job = Job.new()
	job.strip_texture = ImageTexture.create_from_image(strip)
	job.material = ShaderMaterial.new()
	job.material.shader = _shader
	job.material.set_shader_parameter(&"strip", job.strip_texture)
	job.material.set_shader_parameter(&"source_albedo", TeamRecolour.albedo(source_mid))
	job.material.set_shader_parameter(&"target_albedo", TeamRecolour.albedo(target_mid))
	job.viewport = RenderingServer.viewport_create()
	RenderingServer.viewport_set_size(job.viewport, size.x, size.y)
	RenderingServer.viewport_set_transparent_background(job.viewport, true)
	RenderingServer.viewport_set_update_mode(job.viewport, RenderingServer.VIEWPORT_UPDATE_ONCE)
	RenderingServer.viewport_set_active(job.viewport, true)
	RenderingServer.viewport_set_default_canvas_item_texture_filter(
		job.viewport, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	)
	job.canvas = RenderingServer.canvas_create()
	RenderingServer.viewport_attach_canvas(job.viewport, job.canvas)
	job.item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(job.item, job.canvas)
	RenderingServer.canvas_item_set_material(job.item, job.material.get_rid())
	RenderingServer.canvas_item_add_rect(job.item, Rect2(Vector2.ZERO, Vector2(size)), Color.WHITE)
	return job


func _finish(job: Job, strip: Image, target_mid: Color, source_mid: Color) -> Image:
	var texture: RID = RenderingServer.viewport_get_texture(job.viewport)
	var image: Image = RenderingServer.texture_2d_get(texture)
	job.release()
	if image == null or image.is_empty() or image.get_size() != strip.get_size():
		push_error("TeamRecolourPass: the readback failed; using the GDScript twin")
		return TeamRecolour.recolour(strip, target_mid, source_mid)
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	used_gpu = true
	return image


func _fallback(strip: Image, target_mid: Color, source_mid: Color) -> Image:
	if available():
		if (
			strip != null
			and not strip.is_empty()
			and mini(strip.get_width(), strip.get_height()) < MIN_SIDE
		):
			return TeamRecolour.recolour(strip, target_mid, source_mid)
		push_error("TeamRecolourPass: the pass could not start; using the GDScript twin")
		return TeamRecolour.recolour(strip, target_mid, source_mid)
	return strip.duplicate()
