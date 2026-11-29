class_name GuideFieldCache
extends RefCounted
## `GuideDock.field_point` kept between frames, so a frame that asks again allocates and scans
## nothing (ADR 0048 section 6, plan row P592). It compares only `foot`: the caller calls `stale()`
## whenever the safe rect, the dock or the HUD rects it passes were made again (`CoachMark` does in
## `_refresh_dock`, which a resize or turn also runs).

var _point: Vector2 = Vector2.ZERO
var _foot: float = -2.0  ## The foot `_point` was made for; -2 (never a foot) forces the next make.


## Call when the safe rect, the dock or the HUD rects were made again.
func stale() -> void:
	_foot = -2.0


## The field point for `foot`: the card's foot in px, or -1 where the dock's own foot counts.
func point(
	safe: Rect2, dock: Rect2, hud_rects: Dictionary[StringName, Rect2], foot: float
) -> Vector2:
	if foot != _foot:
		_foot = foot
		_point = GuideDock.field_point(safe, dock, hud_rects, foot)
	return _point
