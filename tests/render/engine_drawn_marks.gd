extends StrikeMarkerLayer
## The reference of `render_strike_marker.gd`: the layer as it drew before `StrikeMesh`, with the
## engine's draw functions, one shape at a time.


func _draw() -> void:
	var unit: float = UiScale.base_px_per_dp() / get_canvas_transform().get_scale().x
	var snap: MatchSnapshot = runner.snapshot
	if _aims():
		var spot: Vector2 = IsoProjection.ground_to_px(aim.point.x, aim.point.y)
		_old_zone(spot, aim.radius, MoveMarkerLayer.WARNING, unit)
	var radius: int = StrikeLandings.rupture_radius(snap)
	for player: int in snap.strike_tick.size():
		var landing: int = snap.strike_tick[player]
		if landing == 0:
			continue
		var at: Vector2 = IsoProjection.ground_to_px(snap.strike_x[player], snap.strike_y[player])
		var left: float = float(landing - snap.tick)
		_old_zone(at, radius, MoveMarkerLayer.DANGER, unit)
		var closing: int = closing_radius(radius, left, _first[landing])
		_old_stroke(at, closing, Color.WHITE, STROKE_DP * 0.6 * unit)
		if blinks_on(left):
			_old_triangle(at, unit)


func _old_zone(at: Vector2, radius: int, color: Color, unit: float) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, IsoProjection.GROUND_FLATTEN))
	draw_circle(Vector2.ZERO, IsoProjection.ellipse_px(radius).x, Color(color, FILL_ALPHA))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_old_stroke(at, radius, color, STROKE_DP * unit)


func _old_stroke(at: Vector2, radius: int, color: Color, width: float) -> void:
	_trace(at, radius)
	var outline: float = width + FeedbackStyle.OUTLINE_DP * 2.0
	draw_polyline(_ring, FeedbackStyle.OUTLINE, outline, true)
	draw_polyline(_ring, color, width, true)


func _old_triangle(at: Vector2, unit: float) -> void:
	var half: float = TRIANGLE_DP * unit
	var top: Vector2 = at + Vector2(0.0, -half)
	var corners: PackedVector2Array = [
		top, at + Vector2(half, half), at + Vector2(-half, half), top
	]
	draw_polyline(corners, FeedbackStyle.OUTLINE, (STROKE_DP + 2.0) * unit, true)
	draw_polyline(corners, MoveMarkerLayer.DANGER, STROKE_DP * unit, true)
	var stem: Vector2 = Vector2(0.0, half * 0.35)
	draw_line(at - stem, at + stem * 0.8, MoveMarkerLayer.DANGER, STROKE_DP * unit)
	var dot: Vector2 = at + Vector2(0.0, half * 0.6)
	draw_circle(dot, STROKE_DP * 0.6 * unit, MoveMarkerLayer.DANGER)
