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
## The book's manifest: per row the anchor (cell px) a puff is placed by, a fire's at the foot of
## its flame, and the size of what the row shows (`tools/prerender/bake_fx1.gd`).
const BOOK_MANIFEST: String = "res://assets/art/fx1_spike/fx1_book.json"
const BOOK_CELL: int = 64
const BOOK_FRAMES: int = 16
## The flipbook row of each code (-1: none).
const BOOK_ROW: PackedInt32Array = [-1, 0, 1, 2, 3, 4, 5, 0]
## How much larger than the old sprite's box a code is drawn: soft edges need room.
const GROW: PackedFloat32Array = [1.0, 1.7, 1.7, 1.6, 1.25, 1.0, 1.6, 1.6]
## Route B: what a puff shows, in times the old sprite's box: the width of a cloud, the height of
## a flame (its foot on the burning point), the width of a glow and of a blast.
const SHOWN: PackedFloat32Array = [1.0, 1.35, 1.4, 1.35, 1.15, 1.1, 1.3, 1.35]
## Smoke over a fire is born this far up the flame (route B), so fire and smoke join with no gap.
const SMOKE_START: float = 0.8
## Route B's soot stain round a burning point: its width in times the glow's box, and its alpha.
const STAIN_WIDTH: float = 0.55
const STAIN_ALPHA: float = 0.5
## The hybrid's shader flame starts this far up its box: that point sits on the burning point.
const HYBRID_FOOT: float = 0.12

static var _white: Texture2D = null
static var _book: Texture2D = null
static var _anchor: PackedVector2Array = PackedVector2Array()
static var _shown: PackedVector2Array = PackedVector2Array()

var quads: int = 0  ## Quads painted since the last `begin`.

var _mix: Node2D = Node2D.new()
var _add: Node2D = Node2D.new()
var _mix_rid: RID
var _add_rid: RID
var _tex_rid: RID  ## The mix item's texture: white (A) or the book (B, hybrid).
var _add_tex_rid: RID  ## The add item's: white (A, hybrid) or the book (B).
var _now: float = 0.0


func _init(host: Node2D) -> void:
	_mix.name = "Fx1Mix"
	_add.name = "Fx1Add"
	if FxLook.shaders() or FxLook.fire_shader():
		if _white == null:
			var image: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
			_white = ImageTexture.create_from_image(image)
	if FxLook.baked() and _book == null:
		_book = load(BOOK) as Texture2D
		_read_manifest()
	if FxLook.shaders():
		_mix.material = _shader(SMOKE_SHADER)
		_tex_rid = _white.get_rid()
	elif FxLook.baked():
		_tex_rid = _book.get_rid()
	if FxLook.fire_shader():
		_add.material = _shader(FIRE_SHADER)
		_add_tex_rid = _white.get_rid()
	elif FxLook.baked():
		var adding: CanvasItemMaterial = CanvasItemMaterial.new()
		adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add.material = adding
		_add_tex_rid = _book.get_rid()
	host.add_child(_mix)
	host.add_child(_add)
	_mix_rid = _mix.get_canvas_item()
	_add_rid = _add.get_canvas_item()


static func _read_manifest() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BOOK_MANIFEST))
	for row: Dictionary in data["rows"]:
		_anchor.append(Vector2(row["anchor"][0], row["anchor"][1]))
		_shown.append(Vector2(row["shown"][0], row["shown"][1]))


## How far over its burning point smoke is born above a fire of `scale` (route B; 0 otherwise).
static func smoke_lift(scale: float) -> float:
	if not FxLook.baked():
		return 0.0
	return float(LifeRegions.FIRST[&"fire"].size.y) * scale * SHOWN[Code.FIRE] * SMOKE_START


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
	if FxLook.fire_shader():
		(_add.material as ShaderMaterial).set_shader_parameter(&"now", _now)


## Whether `code` goes to the additive item in the current route.
static func adds(code: int) -> bool:
	if code == Code.FIRE or code == Code.GLOW:
		return true
	return code == Code.BLAST and FxLook.fire_shader()


## Paints a quad of `code` in box `rect` (the old sprite's), `t` of its life old (0 to 1), with a
## look `seed` (0 to 1) and `alpha`. Route A grows the box about its centre, or its foot for a
## fire; route B puts the row's anchor on `spot` (the puff's point: a fire's foot on its burning
## point) and scales the cell so that the puff shows `SHOWN` times the old box.
func quad(code: int, rect: Rect2, t: float, seed: float, alpha: float, spot: Vector2) -> void:
	var adding: bool = adds(code)
	var item: RID = _add_rid if adding else _mix_rid
	quads += 1
	if FxLook.shaders() or (adding and FxLook.fire_shader()):
		var size: Vector2 = rect.size * GROW[code]
		var at: Vector2 = rect.position + (rect.size - size) * Vector2(0.5, 0.5)
		if code == Code.FIRE:
			at.y = rect.end.y - size.y
			if FxLook.baked():  # The hybrid: the shader flame's foot on the burning point.
				at = spot - Vector2(size.x * 0.5, size.y * (1.0 - HYBRID_FOOT))
		elif FxLook.baked():
			at = spot - size * 0.5
		if code == Code.GLOW and FxLook.baked():
			_stain(spot, rect, alpha)
		var look: Color = Color(
			float(code) / 8.0, clampf(t, 0.0, 1.0), seed, clampf(alpha, 0.0, 1.0)
		)
		var texture: RID = _add_tex_rid if adding else _tex_rid
		RenderingServer.canvas_item_add_texture_rect(item, Rect2(at, size), texture, false, look)
		return
	var row: int = BOOK_ROW[code]
	var frame: int = mini(int(t * BOOK_FRAMES), BOOK_FRAMES - 1)
	if code == Code.FIRE:
		frame = (int(_now * 20.0) + int(seed * BOOK_FRAMES)) % BOOK_FRAMES
	elif code == Code.GLOW:
		frame = 0
	var scale: float = rect.size.x * SHOWN[code] / _shown[row].x
	if code == Code.FIRE:
		scale = rect.size.y * SHOWN[code] / _shown[row].y
	var box: Rect2 = Rect2(spot - _anchor[row] * scale, Vector2.ONE * BOOK_CELL * scale)
	var region: Rect2 = Rect2(frame * BOOK_CELL, row * BOOK_CELL, BOOK_CELL, BOOK_CELL)
	var tint: Color = Color(1.0, 1.0, 1.0, alpha)
	if code == Code.STEAM:
		tint = Color(1.25, 1.25, 1.3, alpha * 0.8)
	elif code == Code.FIRE:
		tint = Color(1.7, 1.6, 1.5, alpha)
	elif code == Code.GLOW:  # The fire lights what it stands on, and blackens it.
		tint = Color(1.6, 1.25, 1.0, alpha)
		_stain(spot, rect, alpha)
	var texture: RID = _add_tex_rid if adding else _tex_rid
	RenderingServer.canvas_item_add_texture_rect_region(item, box, texture, region, tint)


## A small soot stain under a burning point's glow (B, hybrid), in the mix item, under the smoke.
func _stain(spot: Vector2, rect: Rect2, alpha: float) -> void:
	var row: int = BOOK_ROW[Code.GLOW]
	var scale: float = rect.size.x * SHOWN[Code.GLOW] / _shown[row].x * STAIN_WIDTH
	var dark: Rect2 = Rect2(spot - _anchor[row] * scale, Vector2.ONE * BOOK_CELL * scale)
	var region: Rect2 = Rect2(0, row * BOOK_CELL, BOOK_CELL, BOOK_CELL)
	var soot: Color = Color(0.05, 0.04, 0.03, minf(1.0, alpha * 4.0) * STAIN_ALPHA)
	RenderingServer.canvas_item_add_texture_rect_region(_mix_rid, dark, _tex_rid, region, soot)
