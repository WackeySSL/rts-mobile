class_name RtsCamera
extends Camera2D
## The RTS camera (ADR 0004 section 6, ADR 0023 section 4, ADR 0050 section 6): pan, pinch about a
## point, the zoom levels of `InputSettings` (four: 0.75, 1, 1.5, 2) and a clamp to the map's
## diamond. It reads no input: TouchInput calls these methods in
## base px (viewport coords). For a PINCH gesture call `pan_by_screen(delta)` first, then
## `pinch(centre, scale)`.
##
## After every move, zoom step and resize the view centre, `position`, is clamped into the map's
## diamond (`IsoProjection.clamp_to_diamond`: its ground point into the map, projected back), so
## the centre never leaves the map in any orientation and at any zoom; the view around it may show
## the clear colour beyond the edge. The engine's `limit_*` is off: an enabled limit rect shifts the
## rendered view away from `position` wherever the centre is within half a view of the diamond's
## edge, which would put every ground tap and every pan off by that shift (a dead zone after
## overscrolling, as the old rect clamp avoided by insetting `position`).
##
## A turn of the phone (ADR 0015 section 4) keeps the world point at the centre and the world size
## per dp: the camera remembers the window's orientation and `UiScale.base_px_per_dp()` from its
## last `size_changed`, and when the orientation differs it stops the snap, rescales the zoom by
## the ratio of the two and puts the snap anchor at the new view centre. The clamp does not depend
## on the view's size, so a turn never moves the centre.

## A ratio of base px per dp this close to 1 is the engine rounding the expanded axis of the
## stretch to whole base px (ADR 0015 section 2), not another screen: the zoom stays on its level.
const TURN_ROUNDING: float = 0.001

@export var settings: InputSettings

var _diamond: PackedVector2Array = PackedVector2Array()  ## The map's corners, world px.
var _anchor: Vector2 = Vector2.ZERO  ## Screen point of the last pinch or step, kept for the snap.
var _snap: Tween = null
var _ease: Tween = null  ## `ease_to`'s move in flight; a pan or a jump ends it.
var _snap_level: int = -1  ## Level the snap in flight heads for, else -1.
var _portrait: bool = false  ## The window's orientation at the last size_changed.
var _bppd: float = 1.0  ## `UiScale.base_px_per_dp()` at the last size_changed.


func _ready() -> void:
	if settings == null:
		settings = InputSettings.new()  # The script defaults are the ADR table.
	var start: float = settings.zoom_levels[clampi(settings.zoom_start_index, 0, _last_level())]
	zoom = Vector2(start, start)
	_anchor = _view_size() * 0.5
	_portrait = UiScale.is_portrait_size(get_tree().root.size)
	_bppd = UiScale.base_px_per_dp()
	limit_enabled = false  # The clamp on `position` is the only bound (class doc).
	get_viewport().size_changed.connect(_on_size_changed)
	_clamp_to_map()


## Sets the map as its diamond in world px, as `IsoProjection.map_diamond` gives it (an empty one
## means no map and no clamp), and clamps the centre into it.
func set_map_rect(diamond: PackedVector2Array) -> void:
	_diamond = diamond
	_clamp_to_map()


## The world follows the fingers, so the camera moves by -delta / zoom.
func pan_by_screen(delta: Vector2) -> void:
	_stop_ease()
	position -= delta / zoom
	_clamp_to_map()


## Zooms by `factor` about the screen point `centre`, within the outer levels widened by
## `pinch_overshoot`. A new pinch cancels a snap in flight. A factor that is not a positive number
## (two fingers on the same point) is ignored, as a NaN zoom would break the camera for good.
func pinch(centre: Vector2, factor: float) -> void:
	if is_nan(factor) or factor <= 0.0:
		return
	_stop_snap()
	_anchor = centre
	_zoom_about(zoom.x * factor, centre)


## Fingers up: snap to the nearest level (by ratio), about the last pinch point.
func end_gesture() -> void:
	_snap_to_level(_target_level())


## One level in or out (`direction` is +1 or -1) about `anchor`, stopping at the ends.
func step_zoom(direction: int, anchor: Vector2) -> void:
	_anchor = anchor
	_snap_to_level(clampi(_target_level() + direction, 0, _last_level()))


## Index of the level nearest to the current zoom, by ratio.
func zoom_level_index() -> int:
	var best: int = 0
	var best_gap: float = INF
	for i: int in settings.zoom_levels.size():
		var gap: float = absf(log(zoom.x / settings.zoom_levels[i]))
		if gap < best_gap:
			best = i
			best_gap = gap
	return best


func visible_world_rect() -> Rect2:
	var view: Vector2 = _view_size() / zoom
	return Rect2(position - view * 0.5, view)


func screen_to_world(p: Vector2) -> Vector2:
	return position + (p - _view_size() * 0.5) / zoom


func world_to_screen(p: Vector2) -> Vector2:
	return (p - position) * zoom + _view_size() * 0.5


func centre_on(world_px: Vector2) -> void:
	_stop_ease()
	position = world_px
	_clamp_to_map()


## Eases the centre to `world_px` over `ms` (clamped into the map like any move); 0 jumps. The
## player's next pan ends it where it stands, so a guide never fights a finger.
func ease_to(world_px: Vector2, ms: int) -> void:
	_stop_ease()
	if ms <= 0 or settings.zoom_snap_ms <= 0 or not is_inside_tree():  # No snap: no ease.
		centre_on(world_px)
		return
	var goal: Vector2 = IsoProjection.clamp_to_diamond(world_px, _diamond)
	_ease = create_tween()
	_ease.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ease.tween_property(self, "position", goal, ms / 1000.0)


## Whether an `ease_to` move is in flight.
func easing() -> bool:
	return _ease != null and _ease.is_valid()


func _stop_ease() -> void:
	if _ease != null:
		_ease.kill()
		_ease = null


func _view_size() -> Vector2:
	return get_viewport_rect().size


## Every resize: a turn first (the orientation differs from the last one seen), then the clamp.
## The orientation and base px per dp are refreshed on a same-orientation resize too, so the next
## turn compares with the metrics just before it. A flip runs this twice; the second run only
## clamps and refreshes the same values.
func _on_size_changed() -> void:
	var portrait: bool = UiScale.is_portrait_size(get_tree().root.size)
	var bppd: float = UiScale.base_px_per_dp()
	if portrait != _portrait:
		_turn(bppd / _bppd)
	_portrait = portrait
	_bppd = bppd
	_clamp_to_map()


## The turn rule of ADR 0015 section 4. `position`, the world point at the centre, is not touched
## (the clamp does not move it either). A turn does not snap to a level: the next gesture end or
## wheel step does.
func _turn(bppd_ratio: float) -> void:
	_stop_snap()
	if absf(bppd_ratio - 1.0) >= TURN_ROUNDING:
		var turned: float = _bounded_zoom(zoom.x * bppd_ratio)
		zoom = Vector2(turned, turned)
	_anchor = _view_size() * 0.5


func _last_level() -> int:
	return settings.zoom_levels.size() - 1


## The level a snap in flight heads for, else the nearest one: half way, the nearest is the old one.
func _target_level() -> int:
	return _snap_level if _snap_level >= 0 and _snap.is_valid() else zoom_level_index()


func _snap_to_level(index: int) -> void:
	_stop_snap()
	var target: float = settings.zoom_levels[index]
	if is_equal_approx(zoom.x, target):
		return
	if settings.zoom_snap_ms <= 0 or not is_inside_tree():
		_zoom_about(target, _anchor)
		return
	_snap = create_tween()
	_snap_level = index
	_snap.tween_method(_zoom_about.bind(_anchor), zoom.x, target, settings.zoom_snap_ms / 1000.0)


func _stop_snap() -> void:
	_snap_level = -1
	if _snap != null:
		_snap.kill()


## Sets the zoom so the world point under screen point `at` stays under it.
func _zoom_about(new_zoom: float, at: Vector2) -> void:
	var world: Vector2 = screen_to_world(at)
	var clamped: float = _bounded_zoom(new_zoom)
	zoom = Vector2(clamped, clamped)
	position = world - (at - _view_size() * 0.5) / zoom
	_clamp_to_map()


## `value` within the outer levels widened by `pinch_overshoot`: the bounds of a pinch.
func _bounded_zoom(value: float) -> float:
	var lowest: float = settings.zoom_levels[0] * (1.0 - settings.pinch_overshoot)
	var highest: float = settings.zoom_levels[_last_level()] * (1.0 + settings.pinch_overshoot)
	return clampf(value, lowest, highest)


func _clamp_to_map() -> void:
	var inside: Vector2 = IsoProjection.clamp_to_diamond(position, _diamond)
	if inside != position:
		position = inside
