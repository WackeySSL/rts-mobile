class_name DeployMarkerLayer
extends Node2D
## What the own player sees of a DEPLOY order after it is sent (ADR 0063 section 8, plan P862):
## while the vehicle drives, a dashed footprint on the ground at its target (a row of the local
## player with `deploy_cell` set and no `ready_tick` yet; the set-up's progress is the chip's ring,
## `DeployOrder.progress`, and the fold-out is `DeployView`'s); gone with the order's cancel (the
## cell goes back to 0) and when the set-up starts. On a `DEPLOY_REFUSED` of the local player the
## footprint at the event's cell turns red for `deploy_refused_ms` (`data/input_settings.tres`): the
## wash and the hatch of the placement ghost (`GhostMarks`) and the glyph of the reason
## (`glyph_reason_*`, never colour alone; `Deploy.NOT_THERE`, a unit that was blocked on the way,
## shows the occupied one, as the ghost does for a refusal it cannot name). Other players' orders
## draw nothing. The glyph and the stroke keep their dp size through any zoom. It is read once per
## published tick and drawn only while it has a mark; a refusal's time is `clock`'s, the match's
## covered clock in the match scene (B22). Where a refusal and a dashed mark share a footprint, only
## the red one draws.

const Z_MARK: int = 58  ## Under the placement ghost (60).
const DRIVING: Color = MoveMarkerLayer.WARNING
const REFUSED: Color = MoveMarkerLayer.DANGER
const WASH_ALPHA: float = 0.3
const HATCH_ALPHA: float = 0.8
const DASH_DP: float = 10.0
const GLYPH_DP: float = 32.0
const FALLBACK_REASON: int = Placement.Reason.OCCUPIED
## The glyph of each placement reason; `Deploy.NOT_THERE` and any other shows the fallback's.
const GLYPHS: Dictionary[int, Texture2D] = {
	Placement.Reason.OUTSIDE: preload("res://assets/art/svg/icons/glyph_reason_outside.svg"),
	Placement.Reason.GROUND: preload("res://assets/art/svg/icons/glyph_reason_ground.svg"),
	Placement.Reason.OCCUPIED: preload("res://assets/art/svg/icons/glyph_reason_occupied.svg"),
	Placement.Reason.TOO_FAR: preload("res://assets/art/svg/icons/glyph_reason_too_far.svg"),
	Placement.Reason.CAP: preload("res://assets/art/svg/icons/glyph_reason_cap.svg"),
}

@export var runner: MatchRunner
@export var settings: InputSettings
@export var world_sort: WorldSort  ## Lifts the footprint onto the plateau it stands on.
@export var ghost_layer: GhostLayer  ## Its marks' page is shared; without one, a page of its own.
## The match's covered clock (B22): a refusal does not run out behind the map, the drawer or the
## pause menu. Without one (a rig) the wall clock.
@export var cover_clock: CoverClock

var clock: Callable = Time.get_ticks_msec  ## Returns ms. Tests replace it.
var draws: int = 0  ## Frames drawn, for the tests.
var last_dashed: int = 0  ## Dashed edges the last frame drew, for the tests.
var last_cells: int = 0  ## Wash and hatch quads the last frame drew, for the tests.
## The glyphs the last frame drew, the first `last_glyph_count` of it, for the tests (a buffer
## that only grows, so a frame allocates nothing).
var last_glyphs: Array[Texture2D] = []
var last_glyph_count: int = 0
var last_glyph_px: float = 0.0  ## Their side on the screen, base px, for the tests.

var _driving: Array[Rect2i] = []  ## Footprints (tiles) of the own vehicles on their way.
var _refused: Array[Rect2i] = []  ## Footprints of the refusals that still show.
var _until: PackedInt64Array = PackedInt64Array()  ## Each refusal's end, `clock` ms (no wrap).
var _glyphs: Array[Texture2D] = []  ## Each refusal's glyph.
var _marks: RuntimeAtlas = null  ## The ghost's page, taken in `_ready`.
var _serial: int = -1
var _was_on: bool = false
var _dp_px: float = 1.0
var _corners: PackedVector2Array = PackedVector2Array()  ## Reused by `_dashed`: no array per frame.


func _init() -> void:
	z_index = Z_MARK
	z_as_relative = false


func _ready() -> void:
	get_viewport().size_changed.connect(_read_dp)
	_read_dp()
	_marks = ghost_layer.marks() if ghost_layer != null else GhostMarks.build()
	if cover_clock != null:
		clock = cover_clock.now_ms
	if runner != null:
		runner.ticked.connect(_on_ticked)
	set_process(false)  # On while a mark shows (`scan`).


func _process(_delta: float) -> void:
	_expire()
	var on: bool = not _driving.is_empty() or not _refused.is_empty()
	if on or _was_on:
		queue_redraw()
	_was_on = on
	if not on:
		set_process(false)  # The last frame without a mark is drawn; nothing until a new one.


## The footprints (column, line, width, height in tiles) of the dashed marks, for the tests.
func driving() -> Array[Rect2i]:
	return _driving


## The footprints of the red marks that still show, for the tests.
func refused() -> Array[Rect2i]:
	_expire()
	return _refused


## Reads `snap` for `player`: the vehicles on their way, and the refusals the tick brought.
@warning_ignore("integer_division")
func scan(snap: MatchSnapshot, player: int) -> void:
	if snap.match_serial != _serial:
		_serial = snap.match_serial
		_refused.clear()
		_until.clear()
		_glyphs.clear()
	_driving.clear()
	var cols: int = snap.map_cols
	for row: int in snap.unit_count():
		var cell: int = snap.deploy_cell[row] - 1
		if snap.owner[row] != player or cell < 0 or snap.ready_tick[row] > 0 or cols <= 0:
			continue
		var target: int = snap.type_deploys_to[snap.type_index[row]]
		if target >= 0:
			_driving.append(Rect2i(Vector2i(cell % cols, cell / cols), _foot(snap, target)))
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		var row: int = snap.index_of(events[at + 1])
		if events[at] != World.Event.DEPLOY_REFUSED or events[at + 5] != player or row < 0:
			continue
		var target: int = snap.type_deploys_to[snap.type_index[row]]
		if target < 0:
			continue
		_refused.append(Rect2i(Vector2i(events[at + 3], events[at + 4]), _foot(snap, target)))
		_until.append(int(clock.call()) + _settings().deploy_refused_ms)
		_glyphs.append(_glyph_of(events[at + 2]))
	if not _driving.is_empty() or not _refused.is_empty():
		set_process(true)
	queue_redraw()


## The footprint of building type `type` as a size in tiles.
static func _foot(snap: MatchSnapshot, type: int) -> Vector2i:
	return Vector2i(snap.type_foot_w[type], snap.type_foot_h[type])


## The glyph of a refusal's reason (a `Placement.Reason`, or `Deploy.NOT_THERE`).
static func _glyph_of(reason: int) -> Texture2D:
	return GLYPHS.get(reason, GLYPHS[FALLBACK_REASON])


func _expire() -> void:
	var now: int = int(clock.call())
	for at: int in range(_refused.size() - 1, -1, -1):
		if now >= _until[at]:
			_refused.remove_at(at)
			_until.remove_at(at)
			_glyphs.remove_at(at)


func _on_ticked(_tick: int) -> void:
	if runner.snapshot != null:
		scan(runner.snapshot, FogLayer.local_player_of(runner))


func _draw() -> void:
	last_dashed = 0
	last_cells = 0
	last_glyph_count = 0
	last_glyph_px = 0.0
	if _driving.is_empty() and _refused.is_empty():
		return
	draws += 1
	for foot: Rect2i in _driving:
		if not _refused.has(foot):  # A redeploy refused on the same cell: the red wins.
			_dashed(foot, DRIVING)
	for at: int in _refused.size():
		_wash(_refused[at])
		_dashed(_refused[at], REFUSED)
		_glyph(_refused[at], _glyphs[at])


## The footprint's outline as four dashed edges on the ground, a dark pass under the colour.
func _dashed(foot: Rect2i, colour: Color) -> void:
	var zoom: float = get_canvas_transform().get_scale().x
	var unit: float = _dp_px / zoom
	var left: int = foot.position.x * World.MILLI_PER_TILE
	var top: int = foot.position.y * World.MILLI_PER_TILE
	var right: int = foot.end.x * World.MILLI_PER_TILE
	var bottom: int = foot.end.y * World.MILLI_PER_TILE
	_corners.resize(4)
	_corners[0] = _ground(left, top)
	_corners[1] = _ground(right, top)
	_corners[2] = _ground(right, bottom)
	_corners[3] = _ground(left, bottom)
	for at: int in 4:
		var from: Vector2 = _corners[at]
		var to: Vector2 = _corners[(at + 1) % 4]
		var wide: float = (FeedbackStyle.STROKE_DP + FeedbackStyle.OUTLINE_DP) * unit
		draw_dashed_line(from, to, FeedbackStyle.OUTLINE, wide, DASH_DP * unit)
		draw_dashed_line(from, to, colour, FeedbackStyle.STROKE_DP * unit, DASH_DP * unit)
		last_dashed += 1


## The red wash and hatch over every cell of the footprint.
func _wash(foot: Rect2i) -> void:
	for line: int in foot.size.y:
		for col: int in foot.size.x:
			var cell: Vector2i = foot.position + Vector2i(col, line)
			_tile(cell, GhostMarks.WASH, Color(REFUSED, WASH_ALPHA))
			_tile(cell, GhostMarks.hatch_for(cell), Color(REFUSED, HATCH_ALPHA))


func _tile(cell: Vector2i, mark: StringName, tint: Color) -> void:
	var region: Rect2i = _marks.region(mark)
	if not region.has_area():
		return
	last_cells += 1
	var rect: Rect2 = GhostLayer.quad_rect(cell, 0)
	var mid: Vector2i = Vector2i(cell) * World.MILLI_PER_TILE + Vector2i.ONE * World.TILE_CENTRE
	rect.position.y -= _lift_of(mid.x, mid.y)
	draw_texture_rect_region(_marks.texture(), rect, Rect2(region), tint)


## The reason's glyph over the footprint's centre, GLYPH_DP across whatever the zoom.
func _glyph(foot: Rect2i, art: Texture2D) -> void:
	if art == null:
		return
	var zoom: float = get_canvas_transform().get_scale().x
	var side: float = GLYPH_DP * _dp_px / zoom
	var middle: Vector2i = (foot.position * 2 + foot.size) * World.MILLI_PER_TILE / 2
	var at: Vector2 = _ground(middle.x, middle.y) - Vector2.ONE * side * 0.5
	draw_texture_rect(art, Rect2(at, Vector2.ONE * side), false, REFUSED)
	if last_glyph_count < last_glyphs.size():
		last_glyphs[last_glyph_count] = art
	else:
		last_glyphs.append(art)  # Grows once, to the most marks drawn together.
	last_glyph_count += 1
	last_glyph_px = side * zoom


## The ground point (milli-tiles) in world px, lifted onto the plateau or ramp it stands on.
func _ground(x: int, y: int) -> Vector2:
	var at: Vector2 = IsoProjection.ground_to_px(x, y)
	at.y -= _lift_of(x, y)
	return at


func _lift_of(x: int, y: int) -> int:
	return world_sort.relief.lift_at(x, y) if world_sort != null else 0


func _read_dp() -> void:
	_dp_px = UiScale.base_px_per_dp()


func _settings() -> InputSettings:
	if settings == null:
		settings = InputSettings.new()  # The script defaults are the ADR table.
	return settings
