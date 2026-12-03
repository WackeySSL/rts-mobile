class_name FlashPlan
extends RefCounted
## The coded quads of `EffectsLayer`'s flashes (P888, plan 2026-12-01-projectile-look.md,
## section 2 point 8): a muzzle flash's and an impact flash's halo (`FxShade.Mode.GLOW`) and core
## (`FxShade.Mode.JET`), planned each frame beside the layer's sprite quads and painted additive
## into the FxUber item that the layer owns, so they cost no draw call of their own. Quad `i` is
## drawn from `origin(i)` turned by `turn(i)` into `rect(i)` (in that transform) with the vertex
## colour `code(i)`, whose alpha is the quad's. `ensure` sizes the arrays once; planning and
## painting allocate nothing. View code only.

var _at: PackedVector2Array = PackedVector2Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _rect: PackedFloat32Array = PackedFloat32Array()
var _code: PackedColorArray = PackedColorArray()
var _count: int = 0
var _drawn: int = 0


## Room for `quads` quads.
func ensure(quads: int) -> void:
	_at.resize(quads)
	_turn.resize(quads)
	_rect.resize(quads * 4)
	_code.resize(quads)
	_count = mini(_count, quads)


## Starts a frame's plan.
func begin() -> void:
	_count = 0


## Adds a quad of `mode` at `origin`, turned by `turn` (radians), into `rect` of that transform.
## `age` is 0 to 1, `seed_byte` 0 to 255 and `alpha` 0 to 1 (`FxShade.encode`).
func add(
	mode: int, origin: Vector2, turn: float, rect: Rect2, age: float, seed_byte: int, alpha: float
) -> void:
	_at[_count] = origin
	_turn[_count] = turn
	var at: int = _count * 4
	_rect[at] = rect.position.x
	_rect[at + 1] = rect.position.y
	_rect[at + 2] = rect.size.x
	_rect[at + 3] = rect.size.y
	_code[_count] = FxShade.encode(mode, age, seed_byte, alpha)
	_count += 1


## Adds a round `FxShade.Mode.GLOW` quad of `diameter` centred on `origin`, at age 0.
func add_glow(origin: Vector2, diameter: float, seed_byte: int, alpha: float) -> void:
	var half: float = 0.5 * diameter
	add(
		FxShade.Mode.GLOW,
		origin,
		0.0,
		Rect2(-half, -half, diameter, diameter),
		0.0,
		seed_byte,
		alpha
	)


## Quads in the plan, and the ones the last `paint` drew.
func count() -> int:
	return _count


func drawn() -> int:
	return _drawn


func origin(index: int) -> Vector2:
	return _at[index]


func turn(index: int) -> float:
	return _turn[index]


func code(index: int) -> Color:
	return _code[index]


func rect(index: int) -> Rect2:
	var at: int = index * 4
	return Rect2(_rect[at], _rect[at + 1], _rect[at + 2], _rect[at + 3])


## A paint that draws nothing (reduced effects, or a hidden layer).
func skip() -> void:
	_drawn = 0


## Paints the plan into `item`, the FxUber item with its material on, from `page` over the UV cell
## `uv` (`FxPage.uv_region`). Leaves the item's transform at identity.
func paint(item: CanvasItem, page: Texture2D, uv: Rect2) -> void:
	_drawn = 0
	for index: int in _count:
		item.draw_set_transform(_at[index], _turn[index])
		item.draw_texture_rect_region(page, rect(index), uv, _code[index])
		_drawn += 1
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
