class_name AirLayer
extends Node2D
## The aircraft (ADR 0036 section 15, plan P243): one node at absolute z 20, above the sorted world
## (10) and under `AirFx` (25) and the bars (30), whose children the engine sorts by their ground
## y (`y_sort_enabled`), high air and low air together. A flyer's rig stands at its projected
## ground point; its Hull is drawn `fly_px` (a low flyer `low_fly_px`) of its sheet above it, its
## Shadow stays on the ground at z 2, under the rings (3) and the fog (4). Both are regions of the
## atlas's second page (`IsoAtlas.page_of`: a flyer's whole sheet is unsorted), so the hulls are one
## draw call and the shadows another: the +2 of the forecast (`test_air_layer_batch.gd`).
## `UnitLayer` has no rig for a flyer (`WorldSort.is_rigless`); everything about one is here.
## Rules, all view only (rule 1): the sim never reads any of it, and range, sight and a tap use
## the ground point.
## - An own flyer is always drawn, an enemy one only where the local player sees its tile (the tile
##   of its position in the tick, `snapshot.cell_of`) or `reveal_enemies` is set.
## - A flyer hovers and bobs (`air_bob_*`) on match time (`LifeClock`, a phase from its id);
##   `life.reduced` turns the bob off. It turns to the direction it moves in, one frame step at a
##   time, and keeps its heading while it hovers.
## - A flyer that dies where it was drawn falls (`air_fall_ms` of match time from the DIED tick): it
##   keeps its heading, drifts `air_fall_drift_milli` along it and its hull sinks to the ground on a
##   square law; then its rig returns to the pool. Every other flag of the DIED (a boarding, a
##   cancelled site) and a death out of sight is no fall. It bursts where it lands
##   (`effects.burst_at`).
## - A flyer whose type has no art (P245 draws it) stands in as the `UnitLayer.Marker` ellipse.
## - A flyer whose sheet has a `rotor` part (row 209) turns its blades at every `rotor` emitter
##   (`RotorSpin`): one squashed node per hub over the hull, the blur disc and the blades in it,
##   regions of the same page in the hulls' call.
## - A craft whose type `air_land_px` lists (the transports, row 215) sets down on its home
##   airfield's pad when it is parked there (`RotorSpin.parked`) and stops its rotor once down; it
##   climbs from the first tick the sim moves it, its rotor spinning up beside the climb. The bob
##   fades with its height over the pad, and a craft killed on the pad falls where it stands.
## Rigs are pooled; a frame sets properties only.

const Z_AIR: int = 20
const HULL: StringName = &"hull"
const SHADOW: StringName = &"shadow"
const ROTOR: StringName = &"rotor"
const SALT_ROTOR: int = 0x52  ## Plus the hub's index for a second or third rotor.
## The sheet's emitter name at a hub (`ArtRotor.EMITTER`), as the sheet stores it.
const ROTOR_EMITTER: String = "rotor"
const NO_FRAME: int = -1
const SALT_BOB: int = 0x41
## A shadow whose ground point lies in a raised cell (`WallLayer.is_wall`) is drawn this far up,
## at this z, so it lies on the wall top (ADR 0053 section 7, A9, P656d5). Every other shadow
## stays at `WorldSort.Z_SHADOW`.
const SHADOW_WALL_LIFT_PX: float = TerrainKitDef.RISE_MAX / 2.0
const Z_SHADOW_WALL: int = 19
## On relief (ADR 0055 section 9, P687b) the hull glides to the ground lift by at least this many
## world px a second, or by the distance the flyer travelled in the frame when that is more.
const GLIDE_MIN_PX_PER_S: float = 64.0
## What stands in for a sheet's `fly_px` and `low_fly_px`: a type with no art, or a sheet of 0.
const DEFAULT_FLY_PX: float = 28.0
const DEFAULT_LOW_FLY_PX: float = 12.0
const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")

@export var runner: MatchRunner
@export var world_sort: WorldSort
@export var life: LifeSettings  ## The bob and the fall (`air_*`).
## Where a fall ends in its burst (the DIED burst of a flyer is this layer's, not `EffectsLayer`'s).
@export var effects: EffectsLayer
@export var reveal_enemies: bool = false
## The walls whose raised cells lift a shadow; none, or `walls_enabled` off, leaves every shadow on
## the ground.
@export var walls: WallLayer
@export var turn_rate: float = 12.0  ## Radians a second a hull turns, as `UnitLayer`'s.

var _serial: int = -1
var _rows_version: int = -1
var _by_id: Dictionary[int, Rig] = {}  ## The rigs of the rows, by unit id.
var _rows: PackedInt32Array = PackedInt32Array()  ## The snapshot rows that are flyers, ascending.
var _rigs: Array[Rig] = []  ## The rig of `_rows[i]`.
var _ids: PackedInt32Array = PackedInt32Array()  ## The unit ids of all rows (the snapshot's own).
var _fields: PackedInt32Array = PackedInt32Array()  ## `RotorSpin.airfields` of the rows.
var _falling: Array[Rig] = []  ## Rigs of flyers that died in sight, oldest first.
var _pool: Array[Rig] = []
var _pool_root: Node2D = null
var _made: int = 0
var _selected: Dictionary[int, bool] = {}  ## Ids of the selected units (`set_selected`).
var _ring_zoom: float = 0.0


## A flyer's rig. `hull` and `shadow` are null-free (a rig with no art hides both and shows the
## `marker`).
class Rig:
	extends Node2D

	var id: int = 0
	var owner_id: int = 0
	var sheet: IsoSheetDef = null
	var hull: Sprite2D = null
	var shadow: Sprite2D = null
	var marker: UnitLayer.Marker = null
	var views: int = 16  ## The hull's frames in a full turn.
	var frame: int = NO_FRAME
	var lift: float = 0.0  ## The drawn height of the hull without the bob, world px at zoom 1.
	var fly: float = 0.0  ## The height of its hover (`lift_of_type`).
	## Landing (row 215): a type `air_land_px` lists lands on its pad at `land` px; `settle` is 0
	## in the air and 1 on the pad (-1 until its first frame), eased on match time from `settle_ms`.
	var lands: bool = false
	var land: float = 0.0
	var settle: float = -1.0
	var rising: bool = false  ## Taking off (the ease-in curve), not landing (smoothstep).
	var settle_ms: float = -1.0
	var phase_ms: int = 0
	var heading: float = 0.0
	var aim: float = 0.0
	var born_ms: float = -1.0  ## Match time of the DIED of a rig that falls, -1 while it flies.
	var drift: Vector2 = Vector2.ZERO
	var origin: Vector2 = Vector2.ZERO  ## Where the fall began.
	var ring: UnitLayer.Ring = null  ## The selection ring on the ground, made when first selected.
	var shadow_up: bool = false  ## The shadow is lifted onto a wall top.
	## On relief: the ground lift (px) the rig node stands at, so its shadow and ring lie on the
	## plateau top; the lift the hull is drawn at (it glides over a cliff edge); the flat ground
	## point of the last frame (INF for a new rig).
	var ground: int = 0
	var glide: float = 0.0
	var flat: Vector2 = Vector2.INF
	## Its rotors (row 209): a squashed node per hub, made the first time a rig needs it and kept
	## with the rig; `hubs` are the sheet's `rotor` emitters the first `hubs.size()` of them show.
	var rotors: Array[Node2D] = []
	var blades: Array[Sprite2D] = []
	var blurs: Array[Sprite2D] = []
	var hubs: PackedInt32Array = PackedInt32Array()
	var hub_px: PackedVector2Array = PackedVector2Array()  ## Each hub from the hull, this frame.
	var hub_phase: PackedFloat32Array = PackedFloat32Array()  ## Each rotor's own start (radians).
	var spin: float = 0.0  ## The blade angle, radians.
	var spin_rev_s: float = 0.0
	var spin_ms: float = -1.0  ## The match time of the last turn; -1 before the first.


func _init() -> void:
	y_sort_enabled = true
	z_index = Z_AIR
	z_as_relative = false


func _ready() -> void:
	if world_sort == null:
		world_sort = WorldSort.new()
		world_sort.runner = runner
		add_child(world_sort)
	_pool_root = Node2D.new()
	_pool_root.name = "Pool"
	_pool_root.visible = false
	add_child(_pool_root)
	if life == null:
		life = DEFAULT_LIFE
	if runner != null:
		runner.ticked.connect(_on_ticked)
	_sync()


func _process(delta: float) -> void:
	var snap: MatchSnapshot = _sync()
	if snap != null:
		var now_ms: float = LifeClock.ms(snap, runner.alpha())
		_place(snap, now_ms, delta)
		_fall(now_ms)


## The flyers that have a rig now (those falling not counted).
func rig_count() -> int:
	return _rigs.size()


## The flyer rigs shown and inside `view` (world px) now: what the perf card counts as drawn, with
## `UnitLayer.count_in` (falling flyers are not counted, as dying ground rigs are not).
func count_in(view: Rect2) -> int:
	var count: int = 0
	for rig: Rig in _rigs:
		if rig != null and rig.visible and view.has_point(rig.position):
			count += 1
	return count


## The flyers falling now.
func falling_count() -> int:
	return _falling.size()


## Rigs made so far, which are the pool's misses.
func rigs_made() -> int:
	return _made


## The selection hook (wired in the scene as `UnitLayer`'s is): a selected flyer wears the ring of
## a ground unit under its shadow, on the ground at its ground point (P244, ADR 0036 section 15).
func set_selected(ids: PackedInt32Array) -> void:
	_selected.clear()
	for id: int in ids:
		_selected[id] = true
	for rig: Rig in _rigs:
		_ring(rig)


## Whether any flyer shows its selection ring (a bar pass may skip `is_ringed` without one).
func has_rings() -> bool:
	return not _selected.is_empty()  # A ring shows only for a selected id.


## Whether flyer `id` shows its selection ring.
func is_ringed(id: int) -> bool:
	var rig: Rig = _by_id.get(id)
	return rig != null and rig.ring != null and rig.ring.visible


## Whether flyer `id` is drawn now: it has a rig (not a falling one) that the fog leaves shown.
func is_shown(id: int) -> bool:
	var rig: Rig = _by_id.get(id)
	return rig != null and rig.visible


## How high above its ground point the top of flyer row `row`'s frame stands: its drawn lift (the
## hover, or lower while it lands, row 215) and the frame's own height (its sheet's `bar_lift_px`).
## Where a selected flyer's health bar sits.
func bar_lift_px(row: int) -> float:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or row < 0 or row >= snap.type_index.size():
		return 0.0
	var type: int = snap.type_index[row]
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	var rig: Rig = _by_id.get(snap.unit_id[row])
	var lift: float = rig.lift if rig != null else lift_of_type(snap, type)
	return lift + SpriteLift.bar_lift_px(sheet, snap.type_armour[type])


## The rig of unit `id`, null for none (a flyer that is gone, a falling one, a ground unit).
func rig_of(id: int) -> Rig:
	return _by_id.get(id)


## The world px point a tap picks flyer `id` at: its rig's ground point raised by its hover, the
## hull of `fill_pick_snapshot` without the bob (ADR 0048 section 13.3). `Vector2.INF` when this
## layer shows no rig for it: gone, falling, hidden by the fog, or a ground unit. Allocates nothing.
func tap_point(id: int) -> Vector2:
	_sync()
	var rig: Rig = _by_id.get(id)
	if rig == null or not rig.visible or rig.born_ms >= 0.0:
		return Vector2.INF
	return rig.global_position - Vector2(0.0, rig.lift + rig.glide - float(rig.ground))


## How high above its ground point the hull of type `type` of `snap` hovers, world px at zoom 1:
## the sheet's `fly_px` (`low_fly_px` for a LOW_AIR type), the default without art. What a tap picks
## the aircraft at (P244). A ground type answers 0.
func lift_of_type(snap: MatchSnapshot, type: int) -> float:
	if not WorldSort.is_flyer(snap, type):
		return 0.0
	var low: bool = snap.type_layer_bit[type] == World.Layer.LOW_AIR
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	var px: int = 0
	if sheet != null:
		px = sheet.low_fly_px if low else sheet.fly_px
	return float(px) if px > 0 else (DEFAULT_LOW_FLY_PX if low else DEFAULT_FLY_PX)


## Lifts the flyers in `out`, the PickSnapshot `UnitLayer` filled (P244): each flyer row gets the
## centre of its hull on the screen (the rig's ground point raised by its hover, `rig.lift`, at the
## camera zoom), the hover as its lift, the radius `UnitPick.fill` gives a ground unit (the larger
## of
## `min_radius_px` and its selection ellipse) and `pickable` 1 while its rig is shown. A flyer that
## is falling or that the fog hides stays 0. The arrays are written in place, nothing is allocated.
func fill_pick_snapshot(out: PickSnapshot, view_camera: RtsCamera, min_radius_px: float) -> void:
	var snap: MatchSnapshot = _sync()
	if snap == null:
		return
	var zoom: float = view_camera.zoom.x
	var count: int = out.ids.size()
	for at: int in _rows.size():
		var row: int = _rows[at]
		var rig: Rig = _rigs[at]
		if row >= count or out.ids[row] != rig.id or not rig.visible or rig.born_ms >= 0.0:
			continue
		var art_px: float = (
			IsoProjection.ellipse_px(snap.type_selection_radius[snap.type_index[row]]).x * zoom
		)
		var at_hull: Vector2 = (
			rig.global_position - Vector2(0.0, rig.lift + rig.glide - float(rig.ground))
		)
		out.screen_pos[row] = view_camera.world_to_screen(at_hull)
		out.lift_px[row] = rig.lift * zoom
		out.radius_px[row] = maxf(min_radius_px, art_px)
		out.pickable[row] = 1


## Brings the rigs up to `runner.snapshot`: all new for another match, merged by unit id when
## `rows_version` moved. Returns the snapshot, null while there is none.
func _sync() -> MatchSnapshot:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return null
	world_sort.sync()  # The atlas of the match, before any rig is dressed from it.
	var new_match: bool = snap.match_serial != _serial
	if new_match or snap.rows_version != _rows_version:
		if new_match:
			_clear()
		_serial = snap.match_serial
		_rows_version = snap.rows_version
		var went: PackedInt32Array = RowDrops.gone(_ids, snap.unit_id)
		if new_match or went.is_empty():
			RowDrops.walks += 1
			_merge(snap)
		else:
			_cut(went)
		_ids = snap.unit_id
	return snap


func _clear() -> void:
	for rig: Rig in _by_id.values():
		_pool_rig(rig)
	for rig: Rig in _falling:
		_pool_rig(rig)
	_by_id.clear()
	_falling.clear()
	_rows.clear()
	_rigs.clear()


## The rows `went` went and no other changed: a flyer among them leaves the lists, and its rig goes
## to the pool unless it falls (`_on_ticked` took it already). What is left is what `_merge` makes.
func _cut(went: PackedInt32Array) -> void:
	var cut: int = 0
	for row: int in went:
		var at: int = _rows.bsearch(row)
		if at == _rows.size() or _rows[at] != row:
			continue
		_rigs.remove_at(at - cut)
		cut += 1
		var rig: Rig = _by_id.get(_ids[row])
		if rig != null:
			_by_id.erase(_ids[row])
			_pool_rig(rig)
	RowDrops.follow(_rows, went)
	RowDrops.follow(_fields, went)


## The rigs the flyer rows of `snap` stand for, by a walk over its rows: a flyer that is still there
## keeps its rig (heading, phase), a new one takes one from the pool, one that is gone is pooled.
func _merge(snap: MatchSnapshot) -> void:
	var old: Dictionary[int, Rig] = _by_id
	var fresh: Dictionary[int, Rig] = {}
	_fields = RotorSpin.airfields(snap)  # Before the new rigs: one may start down on its pad.
	_rows = PackedInt32Array()
	_rigs = []
	for row: int in snap.unit_id.size():
		if not WorldSort.is_flyer(snap, snap.type_index[row]):
			continue
		var id: int = snap.unit_id[row]
		var rig: Rig = old.get(id)
		if rig != null:
			old.erase(id)
		else:
			rig = _new_rig(snap, row)
		fresh[id] = rig
		_rows.append(row)
		_rigs.append(rig)
	for gone: Rig in old.values():
		_pool_rig(gone)
	_by_id = fresh


## A rig for row `row`, dressed and facing east, under this node.
func _new_rig(snap: MatchSnapshot, row: int) -> Rig:
	var type: int = snap.type_index[row]
	var rig: Rig = _pool.pop_back() if not _pool.is_empty() else _make_rig()
	if rig.get_parent() == _pool_root:
		_pool_root.remove_child(rig)
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	var art: bool = (
		sheet != null and sheet.has_part(HULL) and sheet.flies() and not world_sort.atlas.is_empty()
	)
	rig.name = "Air%d" % snap.unit_id[row]
	rig.id = snap.unit_id[row]
	rig.owner_id = snap.owner[row]
	rig.sheet = sheet if art else null
	rig.fly = lift_of_type(snap, type)
	rig.lift = rig.fly
	rig.lands = life.air_land_px.has(snap.type_ids[type])
	rig.land = life.air_land_px.get(snap.type_ids[type], rig.fly)
	rig.settle = -1.0
	rig.settle_ms = -1.0
	rig.rising = false
	rig.phase_ms = LifeClock.pick(rig.id, SALT_BOB, life.air_bob_ms)
	rig.heading = 0.0
	rig.aim = 0.0
	rig.born_ms = -1.0
	rig.frame = NO_FRAME
	rig.ground = 0
	rig.glide = 0.0
	rig.flat = Vector2.INF
	rig.hubs = PackedInt32Array()
	rig.spin = deg_to_rad(float(LifeClock.pick(rig.id, SALT_ROTOR, 360)))
	rig.spin_rev_s = 0.0
	rig.spin_ms = -1.0
	_shadow_to(rig, false)
	rig.hull.visible = art
	rig.shadow.visible = art
	rig.marker.visible = not art
	if art:
		rig.views = sheet.counts[sheet.parts.find(String(HULL))]
		world_sort.dress(rig.hull, sheet, HULL)
		if sheet.has_part(SHADOW):
			world_sort.dress(rig.shadow, sheet, SHADOW)
		_dress_rotors(rig, sheet)
		_turn(rig)
	else:
		rig.marker.colour = world_sort.mid_colour(rig.owner_id)
		rig.marker.radius = IsoProjection.ellipse_px(snap.type_selection_radius[type]).x
		rig.marker.queue_redraw()
	_lift(rig, rig.lift)
	add_child(rig)
	_ring(rig)
	return rig


func _make_rig() -> Rig:
	_made += 1
	var rig: Rig = Rig.new()
	rig.shadow = Sprite2D.new()
	rig.shadow.name = "Shadow"
	rig.shadow.z_index = WorldSort.Z_SHADOW - Z_AIR  # Absolute 2, on the ground.
	rig.add_child(rig.shadow)
	rig.hull = Sprite2D.new()
	rig.hull.name = "Hull"
	rig.add_child(rig.hull)
	rig.marker = UnitLayer.Marker.new()
	rig.marker.name = "Marker"
	rig.add_child(rig.marker)
	return rig


## Takes `rig` out of the tree into the hidden pool, without a texture of the match's pages.
func _pool_rig(rig: Rig) -> void:
	if rig.get_parent() != null:
		rig.get_parent().remove_child(rig)
	rig.hull.texture = null
	rig.shadow.texture = null
	for k: int in rig.rotors.size():
		rig.blades[k].texture = null
		rig.blurs[k].texture = null
		rig.rotors[k].visible = false
	rig.sheet = null
	_pool_root.add_child(rig)
	_pool.append(rig)


## Shows the hull frame (and its shadow's) of the rig's heading: a region is written only when the
## frame index changed.
func _turn(rig: Rig) -> void:
	var dir: int = UnitLayer.frame_of(rig.heading, rig.views)
	if rig.sheet == null or dir == rig.frame:
		return
	rig.frame = dir
	world_sort.show_frame(rig.hull, rig.sheet, HULL, dir, rig.owner_id)
	for k: int in rig.hubs.size():
		rig.hub_px[k] = rig.sheet.emitter_point(rig.hubs[k], dir) * WorldSort.ART_SCALE
		rig.rotors[k].position = rig.hull.position + rig.hub_px[k]
	if rig.sheet.has_part(SHADOW):
		world_sort.show_frame(rig.shadow, rig.sheet, SHADOW, dir, rig.owner_id)


## Shows or hides `rig`'s ring by the selection, making it the first time; sized by `_size_ring`.
func _ring(rig: Rig) -> void:
	var on: bool = _selected.has(rig.id)
	if on and rig.ring == null:
		rig.ring = UnitLayer.Ring.new()
		rig.ring.name = "Ring"
		rig.ring.z_index = Z_SHADOW_WALL if rig.ground > 0 else WorldSort.Z_RING
		rig.ring.z_as_relative = false
		rig.add_child(rig.ring)
		rig.move_child(rig.ring, 1)  # After the shadow, under the hull.
	if rig.ring != null:
		rig.ring.visible = on
		_ring_zoom = 0.0 if on else _ring_zoom  # A ring that shows is sized at the next frame.


## The ring's size, `RingSize`'s, as `UnitLayer._refresh_rings` has it; a dp is `unit` world px.
func _size_ring(snap: MatchSnapshot, row: int, rig: Rig, unit: float) -> void:
	var type: int = snap.type_index[row]
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	RingSize.apply(rig.ring, RingSize.semi_px(sheet, unit), unit, world_sort, rig.owner_id)


## Puts the shadow of `rig` on the ground (z 2) or, `up`, on a wall top (`rise` px up, z 19; a rig
## on relief stands at its ground lift already, so its shadow rises 0). Writes only on a change.
func _shadow_to(rig: Rig, up: bool, rise: float = SHADOW_WALL_LIFT_PX) -> void:
	var y: float = -rise if up else 0.0
	if up == rig.shadow_up and rig.shadow.position.y == y and rig.shadow.z_index == _shadow_z(up):
		return
	rig.shadow_up = up
	rig.shadow.position.y = y
	rig.shadow.z_index = _shadow_z(up)
	if rig.ring != null:  # A selected flyer's ring lies where its shadow does.
		rig.ring.z_index = Z_SHADOW_WALL if up and rise == 0.0 else WorldSort.Z_RING


func _shadow_z(up: bool) -> int:
	return (Z_SHADOW_WALL if up else WorldSort.Z_SHADOW) - Z_AIR


## Raises the hull, or the marker, `px` above the rig's ground point; the shadow stays on it. On
## relief the hull stands at its glided lift, not at the node's ground lift.
func _lift(rig: Rig, px: float) -> void:
	var y: float = -(px + rig.glide - float(rig.ground))
	rig.hull.position.y = y
	rig.marker.position.y = y
	for k: int in rig.hubs.size():
		rig.rotors[k].position = Vector2(0.0, y) + rig.hub_px[k]


## Places the flyers' rigs at the point the sim interpolates to, hides an enemy on a tile the local
## player does not see, turns the rest to where they move, and sets the hover and the bob.
func _place(snap: MatchSnapshot, now_ms: float, delta: float) -> void:
	var alpha: float = runner.alpha()
	var step: float = turn_rate * delta
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts_at: int = (player - 1) * fog.cells
	var bob: bool = not life.reduced and life.air_bob_ms > 0
	var zoom: float = get_canvas_transform().get_scale().x
	var resize: bool = zoom != _ring_zoom
	_ring_zoom = zoom
	var field: ReliefField = world_sort.relief
	var lifting: bool = not field.flat()
	for at: int in _rows.size():
		var row: int = _rows[at]
		var rig: Rig = _rigs[at]
		var shown: bool = true
		if fogged and rig.owner_id != player:
			shown = fog.visible[counts_at + snap.cell_of(snap.pos_x[row], snap.pos_y[row])] > 0
		rig.visible = shown
		if not shown:
			continue
		var from: Vector2 = IsoProjection.ground_to_px(snap.prev_pos_x[row], snap.prev_pos_y[row])
		var to: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		rig.position = from.lerp(to, alpha)
		if walls != null or lifting:  # The cell of the drawn ground point: a byte lookup.
			var x: int = (
				snap.prev_pos_x[row] + int(float(snap.pos_x[row] - snap.prev_pos_x[row]) * alpha)
			)
			var y: int = (
				snap.prev_pos_y[row] + int(float(snap.pos_y[row] - snap.prev_pos_y[row]) * alpha)
			)
			if lifting:
				_stand_on_relief(rig, field.lift_at(x, y), delta)
			if rig.ground > 0:
				_shadow_to(rig, true, 0.0)
			else:
				_shadow_to(rig, walls != null and walls.is_wall(snap.cell_of(x, y)))
		if rig.ring != null and rig.ring.visible and resize:
			_size_ring(snap, row, rig, UiScale.base_px_per_dp() / zoom)
		# As `UnitLayer`: a flyer that moved under half a step in the tick keeps its heading.
		var dx: int = snap.pos_x[row] - snap.prev_pos_x[row]
		var dy: int = snap.pos_y[row] - snap.prev_pos_y[row]
		var speed: int = snap.type_speed[snap.type_index[row]]
		if dx * dx + dy * dy > 0 and 4 * (dx * dx + dy * dy) >= speed * speed:
			rig.aim = atan2(float(dy), float(dx))
		if rig.heading != rig.aim:
			var turn: float = angle_difference(rig.heading, rig.aim)
			rig.heading = rig.aim if absf(turn) <= step else rig.heading + signf(turn) * step
			_turn(rig)
		var parked: bool = rig.lands and RotorSpin.parked(snap, row, _fields)
		if rig.lands:
			_settle(rig, parked, now_ms)
		var sway: float = (
			life.air_bob_px * sin(TAU * (now_ms + rig.phase_ms) / life.air_bob_ms) if bob else 0.0
		)
		var up: float = RotorSpin.height(rig.settle, rig.rising, life) if rig.lands else 1.0
		_lift(rig, rig.lift + sway * up)
		if not rig.hubs.is_empty():
			_spin(rig, RotorSpin.target(parked, rig.settle, life), now_ms, rig.settle > 0.0)


## Sets a landing craft down on its pad or lifts it off (row 215): eases `rig.settle` on match time
## and puts `rig.lift` between its hover and its pad. A new rig starts where it is: down when
## parked (its rotor then starts still), in the air otherwise. A take-off starts the climb the tick
## the sim moves the craft, so it never slides along the deck.
func _settle(rig: Rig, parked: bool, now_ms: float) -> void:
	var rising: bool = not parked
	if rig.settle < 0.0:
		rig.settle = 1.0 if parked else 0.0
	else:
		if rising != rig.rising and rig.settle > 0.0 and rig.settle < 1.0:  # Turned mid-way.
			var share: float = RotorSpin.height(rig.settle, rig.rising, life)
			rig.settle = RotorSpin.settle_at(share, rising, life)
		var elapsed: float = LifeClock.age_ms(now_ms, rig.settle_ms)
		rig.settle = RotorSpin.settled(rig.settle, parked, elapsed, life)
	rig.rising = rising
	rig.settle_ms = now_ms
	rig.lift = rig.land + (rig.fly - rig.land) * RotorSpin.height(rig.settle, rising, life)


## Eases the rig's rotor speed towards `target` (rev/s) over the match time since its last turn
## (spinning up at the take-off rate `from_pad`), turns the blades by it and sets the blur disc's
## opacity: one rotation and one alpha per hub.
func _spin(rig: Rig, target: float, now_ms: float, from_pad: bool = false) -> void:
	if rig.spin_ms < 0.0:  # A new rig starts at its target: it may already be flying.
		rig.spin_rev_s = target
	var elapsed: float = LifeClock.age_ms(now_ms, rig.spin_ms) if rig.spin_ms >= 0.0 else 0.0
	rig.spin_ms = now_ms
	var speed: float = RotorSpin.eased(rig.spin_rev_s, target, elapsed, life, from_pad)
	rig.spin = RotorSpin.turned(rig.spin, rig.spin_rev_s, speed, elapsed)
	rig.spin_rev_s = speed
	var alpha: float = RotorSpin.blur_alpha(speed, life)
	for k: int in rig.hubs.size():
		rig.blades[k].rotation = rig.spin + rig.hub_phase[k] + RotorSpin.PLAN_TURN
		rig.blurs[k].modulate.a = alpha


## Dresses `rig`'s rotors from `sheet`: one squashed node per `rotor` emitter (made when the rig has
## fewer), the blur disc and the blades in it, for the rig's owner. None without a `rotor` part.
func _dress_rotors(rig: Rig, sheet: IsoSheetDef) -> void:
	rig.hubs = PackedInt32Array()
	if sheet.has_part(ROTOR):
		for index: int in sheet.emitters.size():
			if sheet.emitters[index] == ROTOR_EMITTER:
				rig.hubs.append(index)
	while rig.rotors.size() < rig.hubs.size():
		var node: Node2D = Node2D.new()
		node.name = "Rotor%d" % rig.rotors.size()
		node.scale = RotorSpin.SQUASH
		var blur: Sprite2D = Sprite2D.new()
		blur.name = "Blur"
		node.add_child(blur)
		var blade: Sprite2D = Sprite2D.new()
		blade.name = "Blades"
		node.add_child(blade)
		rig.add_child(node)
		rig.rotors.append(node)
		rig.blurs.append(blur)
		rig.blades.append(blade)
	rig.hub_px.resize(rig.hubs.size())
	rig.hub_phase.resize(rig.hubs.size())
	for k: int in rig.rotors.size():
		var on: bool = k < rig.hubs.size()
		rig.rotors[k].visible = on
		if not on:
			continue
		rig.rotors[k].rotation = 0.0
		# The first rotor turns at the rig's angle; the others each at their own (a squad's three).
		var phase: int = LifeClock.pick(rig.id, SALT_ROTOR + k, 360) if k > 0 else 0
		rig.hub_phase[k] = deg_to_rad(float(phase))
		world_sort.dress(rig.blurs[k], sheet, ROTOR)
		world_sort.dress(rig.blades[k], sheet, ROTOR)
		world_sort.show_frame(rig.blurs[k], sheet, ROTOR, -1, rig.owner_id, RotorSpin.BLUR)
		world_sort.show_frame(rig.blades[k], sheet, ROTOR, -1, rig.owner_id, RotorSpin.BLADES)
		rig.blurs[k].modulate.a = 0.0
		rig.blades[k].rotation = rig.spin + rig.hub_phase[k] + RotorSpin.PLAN_TURN


## Stands `rig`, whose node is at its flat ground point, at the ground lift `ground` (px): the node,
## so the shadow and the ring lie on the plateau top, and the hull's lift glides towards it by the
## distance travelled in the frame, at least `GLIDE_MIN_PX_PER_S`, so it does not jump at a cliff.
func _stand_on_relief(rig: Rig, ground: int, delta: float) -> void:
	var flat: Vector2 = rig.position
	var step: float = maxf(flat.distance_to(rig.flat), GLIDE_MIN_PX_PER_S * delta)
	rig.glide = move_toward(rig.glide, float(ground), step)
	rig.flat = flat
	rig.ground = ground
	rig.position = flat - Vector2(0.0, float(ground))


## Advances the falls on match time and pools a rig whose fall is over.
func _fall(now_ms: float) -> void:
	var at: int = 0
	while at < _falling.size():
		var rig: Rig = _falling[at]
		var t: float = LifeClock.age_ms(now_ms, rig.born_ms) / float(maxi(life.air_fall_ms, 1))
		if t >= 1.0:
			_falling.remove_at(at)
			if effects != null:
				effects.burst_at(rig.origin + rig.drift)
			_pool_rig(rig)
			continue
		rig.position = rig.origin + rig.drift * t
		if walls != null and runner.snapshot != null and rig.ground == 0:
			var at_milli: Vector2i = IsoProjection.px_to_ground(rig.position)
			_shadow_to(rig, walls.is_wall(runner.snapshot.cell_of(at_milli.x, at_milli.y)))
		_lift(rig, rig.lift + (minf(rig.lift, 0.0) - rig.lift) * t * t)  # A landed hull stays down.
		if not rig.hubs.is_empty():
			_spin(rig, 0.0, now_ms)
		at += 1


## A DIED of a flyer drawn at its last frame starts its fall; the rig leaves the rows' map, so the
## next merge does not pool it. The tick's events are read once, here, as `EffectsLayer` reads them.
func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap == null or snap.match_serial != _serial or _by_id.is_empty():
		return
	var events: PackedInt32Array = snap.events
	var player: int = FogLayer.local_player_of(runner)
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] != World.Event.DIED:
			continue
		var rig: Rig = _by_id.get(events[at + 1])
		var flag: int = events[at + Removal.DIED_FLAG_AT]
		if rig == null or flag == Removal.FLAG_BOARDED or flag == Removal.FLAG_CANCELLED:
			continue
		var seen: bool = (
			reveal_enemies
			or rig.owner_id == player
			or FogLayer.is_seen(snap, player, events[at + 2], events[at + 3])
		)
		if not seen or not rig.visible:
			continue
		_by_id.erase(rig.id)
		rig.born_ms = LifeClock.tick_ms(snap.tick)
		rig.origin = rig.position
		var drift: float = life.air_fall_drift_milli * (1.0 - maxf(rig.settle, 0.0))  # Not off a pad.
		rig.drift = IsoProjection.ground_to_px(
			roundi(cos(rig.heading) * drift), roundi(sin(rig.heading) * drift)
		)
		_falling.append(rig)
