extends Node2D
## Developer tool for `unit_marker_shots.gd`: draws one selection-marker option over the selected
## rigs of `unit_layer` and hides their real Ring, so the shots show the option in the real game.
## Not part of the game; no shipped layer reads it. Modes:
##   ring   today's Ring, untouched (the before)
##   frame  A: the buildings' four screen-aligned brackets (HealthBarLayer's frame, P115b) round
##          the unit's silhouette box, white with a dark edge
##   arcs   B: four arcs with gaps on a 2:1 ground ellipse, under the sprites
##   ticks  C: an L-tick at each corner of a 2:1 ground diamond, under the sprites
## Strokes are in dp, the same on screen at every zoom; the size follows the unit's drawn footprint
## (`RingSize.footprint_px`), so a squad gets a small marker and a heavy tank a large one.

const WHITE: Color = Color("FFFFFF")
const EDGE: Color = Color("1C2127")
const THICK_DP: float = 2.0
const EDGE_DP: float = 1.0
const MARGIN_DP: float = 4.0
const MIN_DP: float = 12.0
const ARM_DP: float = 12.0  ## HealthBarLayer.FRAME_ARM_DP.
const ARC_DEG: float = 56.0  ## Each of the four arcs; the gaps are the rest of the quarter.
const ARC_STEPS: int = 14
const TICK_SHARE: float = 0.3  ## A tick's arm, as a share of the diamond's edge.
const DIAMOND_GROW: float = 1.12  ## The diamond reaches a bit past the ellipse at its corners.

var unit_layer: UnitLayer
var mode: StringName = &"ring"


func _ready() -> void:
	z_as_relative = false


func _process(_delta: float) -> void:
	z_index = WorldSort.Z_BARS if mode == &"frame" else WorldSort.Z_RING
	queue_redraw()


func _draw() -> void:
	var runner: MatchRunner = unit_layer.runner
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	var unit: float = UiScale.base_px_per_dp() / unit_layer.camera.zoom.x
	for row: int in snap.unit_id.size():
		var rig: Node2D = unit_layer.rig(row)
		if rig == null or not unit_layer.is_ringed(row):
			continue
		var ring: Sprite2D = rig.get("ring")
		ring.self_modulate.a = 1.0 if mode == &"ring" else 0.0
		if mode == &"ring":
			continue
		var ground: Vector2 = rig.global_position + (rig.get("shift") as Vector2)
		var type: int = snap.type_index[row]
		var sheet: IsoSheetDef = unit_layer.world_sort.sheet(snap.type_ids[type])
		var foot: float = RingSize.footprint_px(sheet)
		var semi: float = maxf(foot + MARGIN_DP * unit, MIN_DP * unit)
		match mode:
			&"frame":
				_frame(ground, foot, unit_layer.bar_lift_px(row), unit)
			&"arcs":
				_arcs(ground, semi, unit)
			&"ticks":
				_ticks(ground, semi * DIAMOND_GROW, unit)


func _frame(ground: Vector2, foot: float, lift: float, unit: float) -> void:
	var pad: float = 2.0 * unit
	var box: Rect2 = Rect2(
		ground + Vector2(-foot - pad, -lift - pad), Vector2(2.0 * (foot + pad), lift + 0.5 * foot)
	)
	box.size.y += 2.0 * pad
	var arm: float = minf(ARM_DP * unit, 0.4 * minf(box.size.x, box.size.y))
	var thick: float = THICK_DP * unit
	for outline: int in 2:
		for corner: int in 4:
			var way: Vector2 = Vector2(-1.0 if corner & 1 else 1.0, -1.0 if corner & 2 else 1.0)
			var at: Vector2 = Vector2(
				box.end.x if corner & 1 else box.position.x,
				box.end.y if corner & 2 else box.position.y
			)
			for along: Vector2 in [Vector2(arm, thick), Vector2(thick, arm)]:
				var rect: Rect2 = Rect2(at, along * way).abs()
				if outline == 0:
					draw_rect(rect.grow(EDGE_DP * unit), EDGE)
				else:
					draw_rect(rect, WHITE)


func _arcs(ground: Vector2, semi: float, unit: float) -> void:
	var lines: Array[PackedVector2Array] = []
	for quarter: int in 4:
		var mid: float = deg_to_rad(90.0 * quarter)
		var half: float = deg_to_rad(ARC_DEG * 0.5)
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in ARC_STEPS + 1:
			var t: float = mid - half + 2.0 * half * step / ARC_STEPS
			points.append(ground + Vector2(cos(t) * semi, sin(t) * semi * 0.5))
		lines.append(points)
	_stroke(lines, unit)


func _ticks(ground: Vector2, semi: float, unit: float) -> void:
	var corners: Array[Vector2] = [
		Vector2(semi, 0.0), Vector2(0.0, semi * 0.5), Vector2(-semi, 0.0), Vector2(0.0, -semi * 0.5)
	]
	var lines: Array[PackedVector2Array] = []
	for k: int in 4:
		var at: Vector2 = corners[k]
		var next: Vector2 = corners[(k + 1) % 4]
		var last: Vector2 = corners[(k + 3) % 4]
		(
			lines
			. append(
				PackedVector2Array(
					[
						ground + at.lerp(last, TICK_SHARE),
						ground + at,
						ground + at.lerp(next, TICK_SHARE),
					]
				)
			)
		)
	_stroke(lines, unit)


## Each line twice: the dark edge, then the white stroke over it.
func _stroke(lines: Array[PackedVector2Array], unit: float) -> void:
	for line: PackedVector2Array in lines:
		draw_polyline(line, EDGE, (THICK_DP + 2.0 * EDGE_DP) * unit, true)
	for line: PackedVector2Array in lines:
		draw_polyline(line, WHITE, THICK_DP * unit, true)
