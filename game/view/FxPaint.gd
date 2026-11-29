class_name FxPaint
extends RefCounted
## SPIKE (FX1, not for merge): paints the fire, smoke, dust and blast quads of a host layer in the
## look `FxLook` picks, into two child canvas items of the host: `mix` (smoke, soot, dust, steam;
## route B's blasts) and `add` (fire, glow; route A's blasts), drawn in that order over the host's
## own quads. Route A ("a") draws each quad with a white texture and a procedural shader that reads
## the quad's code, age, seed and alpha from its vertex colour; route B ("b") draws a frame of the
## baked flipbook atlas, picked from the age (a fire loops on match time). The rings, their births
## and their timing are the host's, unchanged. Allocates nothing per frame.

enum Code { NONE, SMOKE, SOOT, DUST, FIRE, GLOW, BLAST, STEAM }

const SMOKE_SHADER: String = "res://game/view/fx1_smoke.gdshader"
const FIRE_SHADER: String = "res://game/view/fx1_fire.gdshader"
const BOOK: String = "res://assets/art/fx1_spike/fx1_book.png"
const BOOK_CELL: int = 64
const BOOK_FRAMES: int = 16
## The flipbook row of each code (-1: none).
const BOOK_ROW: PackedInt32Array = [-1, 0, 1, 2, 3, 4, 5, 0]
## How much larger than the old sprite's box a code is drawn: soft edges need room.
const GROW: PackedFloat32Array = [1.0, 1.7, 1.7, 1.6, 1.25, 1.0, 1.6, 1.6]
## Route B's flipbook cells hold more air round a puff, so they are drawn larger still.
const BOOK_GROW: PackedFloat32Array = [1.0, 1.25, 1.25, 1.2, 1.6, 1.3, 1.25, 1.25]

static var _white: Texture2D = null
static var _book: Texture2D = null

var quads: int = 0  ## Quads painted since the last `begin`.

var _mix: Node2D = Node2D.new()
var _add: Node2D = Node2D.new()
var _mix_rid: RID
var _add_rid: RID
var _tex_rid: RID
var _now: float = 0.0


func _init(host: Node2D) -> void:
	_mix.name = "Fx1Mix"
	_add.name = "Fx1Add"
	if FxLook.shaders():
		_mix.material = _shader(SMOKE_SHADER)
		_add.material = _shader(FIRE_SHADER)
		if _white == null:
			var image: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
			_white = ImageTexture.create_from_image(image)
		_tex_rid = _white.get_rid()
	elif FxLook.baked():
		var adding: CanvasItemMaterial = CanvasItemMaterial.new()
		adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add.material = adding
		if _book == null:
			_book = load(BOOK) as Texture2D
		_tex_rid = _book.get_rid()
	host.add_child(_mix)
	host.add_child(_add)
	_mix_rid = _mix.get_canvas_item()
	_add_rid = _add.get_canvas_item()


static func _shader(path: String) -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = load(path) as Shader
	return made


## Empties both items for a new frame at match time `now_ms`.
func begin(now_ms: float) -> void:
	_now = now_ms / 1000.0
	quads = 0
	RenderingServer.canvas_item_clear(_mix_rid)
	RenderingServer.canvas_item_clear(_add_rid)
	if FxLook.shaders():
		(_mix.material as ShaderMaterial).set_shader_parameter(&"now", _now)
		(_add.material as ShaderMaterial).set_shader_parameter(&"now", _now)


## Whether `code` goes to the additive item in the current route.
static func adds(code: int) -> bool:
	if code == Code.FIRE or code == Code.GLOW:
		return true
	return code == Code.BLAST and FxLook.shaders()


## Paints a quad of `code` in box `rect` (the old sprite's), `t` of its life old (0 to 1), with a
## look `seed` (0 to 1) and `alpha`. The box grows about its centre, or its foot for a fire.
func quad(code: int, rect: Rect2, t: float, seed: float, alpha: float) -> void:
	var grow: float = GROW[code] * (BOOK_GROW[code] if FxLook.baked() else 1.0)
	var size: Vector2 = rect.size * grow
	var at: Vector2 = rect.position + (rect.size - size) * Vector2(0.5, 0.5)
	if code == Code.FIRE:
		at.y = rect.end.y - size.y
	var box: Rect2 = Rect2(at, size)
	var item: RID = _add_rid if adds(code) else _mix_rid
	quads += 1
	if FxLook.shaders():
		var look: Color = Color(
			float(code) / 8.0, clampf(t, 0.0, 1.0), seed, clampf(alpha, 0.0, 1.0)
		)
		RenderingServer.canvas_item_add_texture_rect(item, box, _tex_rid, false, look)
		return
	var row: int = BOOK_ROW[code]
	var frame: int = mini(int(t * BOOK_FRAMES), BOOK_FRAMES - 1)
	if code == Code.FIRE:
		frame = (int(_now * 20.0) + int(seed * BOOK_FRAMES)) % BOOK_FRAMES
	elif code == Code.GLOW:
		frame = 0
	var region: Rect2 = Rect2(frame * BOOK_CELL, row * BOOK_CELL, BOOK_CELL, BOOK_CELL)
	var tint: Color = Color(1.0, 1.0, 1.0, alpha)
	if code == Code.STEAM:
		tint = Color(1.25, 1.25, 1.3, alpha * 0.8)
	elif code == Code.FIRE:
		tint = Color(1.7, 1.6, 1.5, alpha)
	RenderingServer.canvas_item_add_texture_rect_region(item, box, _tex_rid, region, tint)
