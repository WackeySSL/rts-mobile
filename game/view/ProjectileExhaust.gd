class_name ProjectileExhaust
extends RefCounted
## The hot exhaust of the missiles (P883, plan `docs/plans/2026-12-01-projectile-look.md` section 2
## point 3): behind each missile's nozzle a halo, a flame and a core, drawn additive by the FX uber
## shader (`fx_uber.gdshader`, twin `FxShade`) into the FxUber item that `EffectsLayer` owns, so the
## exhaust costs no draw call of its own (the forecast of `PerfBases` is unchanged).
## `ProjectileLayer` plans one exhaust per drawn missile quad (`begin`, `add`: the nozzle point and
## the way back, from the same move that turns the body; a quad it hides in the fog gets none, and
## a shell none) and `paint` draws them. Each is three coded quads over the UV cell of the effects
## page, in this order:
## - the halo, `FxShade.Mode.GLOW`: the radial ramp in `glow_color`, centred a little behind the
##   nozzle;
## - the flame, `FxShade.Mode.JET`: a flame lying back along the heading, its base on the nozzle,
##   which flickers on match time as every shader flame does (the uniform `now_ms` of the item;
##   nothing here reads a clock) and is cooled by `LifeSettings.proj_flame_age` towards orange;
## - the core, a shorter, fatter JET at age 0: its hottest stop, white-yellow, on the flame's base.
## The sizes, alphas and the nozzle's place per kind are `LifeSettings.proj_tail`, `proj_flame`,
## `proj_core` and `proj_halo`. Planning and painting allocate nothing once `ensure` has sized the
## arrays; `refresh` fills the per-kind table. View code only.

enum Part { HALO, FLAME, CORE }

## Floats per kind in the table: the nozzle's distance in tiles and the rim's px, then (from
## `FIRST`) three per part (the halo's diameter, alpha and offset behind the nozzle; the length,
## width and alpha of the flame and of the core).
const STRIDE: int = 11
const FIRST: int = 2
const PARTS: int = 3  ## Coded quads of one exhaust.
const SEED_CORE: int = 97  ## Added to the seed byte, so the core's noise is not the flame's.

var _names: Array[StringName] = []
var _flame_age: float = 0.3  ## LifeSettings.proj_flame_age, read in `refresh`.
var _table: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _drawn: int = 0
## Per exhaust: the nozzle's place (layer px), the screen angle pointing back from the body, its
## kind (an index of the layer's kinds) and its seed byte.
var _nozzle: PackedVector2Array = PackedVector2Array()
var _back: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedByteArray = PackedByteArray()
var _seed: PackedByteArray = PackedByteArray()


func _init(names: Array[StringName]) -> void:
	_names = names
	_table.resize(names.size() * STRIDE)


## Room for `slots` exhausts (the layer's `_grow`, when the snapshot has more slots than before).
func ensure(slots: int) -> void:
	_nozzle.resize(slots)
	_back.resize(slots)
	_kind.resize(slots)
	_seed.resize(slots)


## Fills the table from `settings` for the kinds of `_init` (the layer's kind order). A kind with no
## `proj_tail` row has a nozzle at 0 and no exhaust. Allocates nothing.
func refresh(settings: LifeSettings) -> void:
	_flame_age = settings.proj_flame_age
	for kind: int in _names.size():
		var name: StringName = _names[kind]
		var at: int = kind * STRIDE
		var halo: Vector3 = settings.proj_halo.get(name, Vector3.ZERO)
		var flame: Vector3 = settings.proj_flame.get(name, Vector3.ZERO)
		var core: Vector3 = settings.proj_core.get(name, Vector3.ZERO)
		_table[at] = settings.proj_tail.get(name, 0.0)
		_table[at + 1] = settings.proj_rim.get(name, 0.0)
		for axis: int in 3:
			_table[at + FIRST + axis] = halo[axis]
			_table[at + FIRST + 3 + axis] = flame[axis]
			_table[at + FIRST + 6 + axis] = core[axis]


## Starts a frame's plan.
func begin() -> void:
	_count = 0


## How far behind a missile's centre its nozzle is, in tiles (0: this kind has no exhaust).
func tail_tiles(kind: int) -> float:
	return _table[kind * STRIDE]


## How much farther than `tail_tiles` the body's visible tail reaches, in px: the dark nozzle ring's
## end cap is an ellipse on the screen, which sticks out past the centre of the cap.
func rim_px(kind: int) -> float:
	return _table[kind * STRIDE + 1]


## The vector from a missile's centre to its nozzle on the screen: `tail_tiles` (and `rim_px`) back
## along the move (`move_x`, `move_y`, any unit) as the projection shows it, then turned by `tilt`.
## `scale` is the body's drawn width over its natural one, so a body drawn larger moves its tail.
## `ZERO` for a missile that did not move (no heading) or a kind with no exhaust.
static func nozzle_back(
	tail_tiles: float, rim_px: float, scale: float, move_x: float, move_y: float, tilt: float
) -> Vector2:
	var length: float = sqrt(move_x * move_x + move_y * move_y)
	if length <= 0.0 or tail_tiles <= 0.0:
		return Vector2.ZERO
	var along: Vector2 = Vector2(
		IsoProjection.HALF_W * (move_x - move_y), IsoProjection.HALF_H * (move_x + move_y)
	)
	var back: Vector2 = -along * (tail_tiles * scale / length)
	back += back.normalized() * rim_px * scale
	return back.rotated(tilt)


## Plans the exhaust of a missile of kind `kind` whose body stands at `centre` (layer px), its
## nozzle `tail` px from it (the vector from the centre to the nozzle). `seed_byte` varies the
## noise from one missile to the next.
func add(centre: Vector2, tail: Vector2, kind: int, seed_byte: int) -> void:
	_nozzle[_count] = centre + tail
	_back[_count] = tail.angle()
	_kind[_count] = kind
	_seed[_count] = seed_byte & 255
	_count += 1


## Exhausts in the plan, and the coded quads the last `paint` drew.
func count() -> int:
	return _count


func drawn() -> int:
	return _drawn


## A paint that draws nothing (the layer is hidden).
func skip() -> void:
	_drawn = 0


## The nozzle of exhaust `index` (layer px), the screen angle it points back at, and its kind.
func nozzle(index: int) -> Vector2:
	return _nozzle[index]


func back_angle(index: int) -> float:
	return _back[index]


func kind(index: int) -> int:
	return _kind[index]


## Whether part `part` of exhaust `index` is drawn: its size and alpha are above 0.
func part_drawn(index: int, part: int) -> bool:
	var at: int = _kind[index] * STRIDE + FIRST + part * 3
	if part == Part.HALO:
		return _table[at] > 0.0 and _table[at + 1] > 0.0
	return _table[at] > 0.0 and _table[at + 1] > 0.0 and _table[at + 2] > 0.0


## The vertex colour part `part` of exhaust `index` is drawn with (`FxShade.encode`).
func part_code(index: int, part: int) -> Color:
	var at: int = _kind[index] * STRIDE + FIRST + part * 3
	var seed_byte: int = _seed[index]
	match part:
		Part.HALO:
			return FxShade.encode(FxShade.Mode.GLOW, 0.0, seed_byte, _table[at + 1])
		Part.FLAME:
			return FxShade.encode(FxShade.Mode.JET, _flame_age, seed_byte, _table[at + 2])
	return FxShade.encode(FxShade.Mode.JET, 0.0, (seed_byte + SEED_CORE) & 255, _table[at + 2])


## The transform's origin of part `part`: the nozzle, or for the halo its centre behind it.
func part_origin(index: int, part: int) -> Vector2:
	if part != Part.HALO:
		return _nozzle[index]
	var at: int = _kind[index] * STRIDE + FIRST
	return _nozzle[index] + Vector2.from_angle(_back[index]) * _table[at + 2]


## The transform's rotation of part `part`: a jet lies back along the heading, the halo is round.
func part_angle(index: int, part: int) -> float:
	return 0.0 if part == Part.HALO else _back[index]


## The rect of part `part` in its own transform: the halo's square centred on the origin, a jet's
## from its base at the origin along +x.
func part_rect(index: int, part: int) -> Rect2:
	var at: int = _kind[index] * STRIDE + FIRST + part * 3
	if part == Part.HALO:
		return Rect2(-0.5 * _table[at], -0.5 * _table[at], _table[at], _table[at])
	return Rect2(0.0, -0.5 * _table[at + 1], _table[at], _table[at + 1])


## Paints the plan into `item`, the FxUber item with its material on, from the page `page` over the
## UV cell `uv` (`FxPage.uv_region`): per exhaust the halo, the flame, then the core. Leaves the
## item's transform at identity. Allocates nothing.
func paint(item: CanvasItem, page: Texture2D, uv: Rect2) -> void:
	_drawn = 0
	for index: int in _count:
		for part: int in PARTS:
			if not part_drawn(index, part):
				continue
			item.draw_set_transform(part_origin(index, part), part_angle(index, part))
			item.draw_texture_rect_region(page, part_rect(index, part), uv, part_code(index, part))
			_drawn += 1
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
