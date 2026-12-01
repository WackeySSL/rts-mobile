class_name MissionObjects
extends Node2D
## The mission mechanics on the map (ADR 0056 section 14, plan row P727a), from the snapshot's
## mechanics (P726, P725) and P729's art; MissionMarkers draws the area outlines and target rings.
## Two layers: this node on the ground at z 3 (with the selection rings, under the rows) and its
## `overhead` child over the rows and their bars (z 31). The fog rules hold:
## - the captive sign floats over a site's holding building only once the snapshot names it
##   (`mission_site_holding`: seen, or its last-seen record, where the sign then stays);
## - an item is drawn only once the player has found it (an unfound one is masked, state -1):
##   lying at its last place, or as the carried icon over its holder; a delivered one not at all;
## - the extraction flare (ground mark and smoke) stands in each site's extraction area while a
##   captive of the site is still LIVE;
## - a charge or claim ring fills round a target the player sees, one of nine steps per check;
## - while an UNSEEN objective is ACTIVE, every enemy row the player sees shows its sight as a
##   watch ring (P729's ring is drawn at 4 tiles and scaled by sight / 4 tiles);
## - a started convoy shows the dots of its route from its waypoint on.
## The marks are found again on a new snapshot tick only; a frame between draws what it holds and
## allocates nothing.

const Z_GROUND: int = 3
const Z_OVERHEAD: int = 31
const ART: String = "res://assets/art/svg/missions/"
const SIGN: Texture2D = preload(ART + "captive_sign.svg")
const CARRIED: Texture2D = preload(ART + "carried.svg")
const FLARE: Texture2D = preload(ART + "flare_mark.svg")
const WATCH: Texture2D = preload(ART + "watch_ring.svg")
const DOT: Texture2D = preload(ART + "route_dot.svg")
## The anchors of the art (the headers of P729's SVG), in the SVG's own px: the import scale halves
## them for the 0.5 imports (rings and the watch ring import at 1.0 and anchor at their centre).
const SIGN_ANCHOR: Vector2 = Vector2(48, 90)
const CARRIED_ANCHOR: Vector2 = Vector2(40, 80)
const SMOKE_ANCHOR: Vector2 = Vector2(88, 328)
const SMOKE_FRAMES: int = 4
const SMOKE_TICKS: int = 4  ## Ticks per smoke frame.
const RING_STEPS: int = 8  ## Steps 0 to 8: nine ring frames.
const WATCH_TILES: int = 4  ## The watch ring art's radius.
const DOT_SPACING: int = 700  ## Milli-tiles between route dots.
const LIFT_SIGN: float = 56.0  ## Px over a building's ground point for the sign's tip.
const LIFT_CARRIED: float = 30.0  ## Px over a unit's ground point for the carried icon's tip.

@export var runner: MatchRunner
## The unit layer, for its WorldSort's relief.
@export var unit_layer: UnitLayer

var builds: int = 0  ## Mark rebuilds, for the tests.
var overhead: Node2D

var _smoke: Array[Texture2D] = []
var _charge: Array[Texture2D] = []
var _claim: Array[Texture2D] = []
var _items: Dictionary[StringName, Texture2D] = {}
## The marks of the last tick: per layer a texture and its rect (world px); `_count` per layer.
var _tex: Array = [[], []]
var _rect: Array = [PackedVector2Array(), PackedVector2Array()]
var _count: PackedInt32Array = PackedInt32Array([0, 0])
var _tick: int = -1
var _serial: int = -1


func _init() -> void:
	z_index = Z_GROUND
	z_as_relative = false
	overhead = Node2D.new()
	overhead.z_index = Z_OVERHEAD
	overhead.z_as_relative = false
	overhead.draw.connect(_draw_layer.bind(1, overhead))
	add_child(overhead)
	for frame: int in SMOKE_FRAMES:
		_smoke.append(load(ART + "flare_smoke_f%d.svg" % frame) as Texture2D)
	for step: int in RING_STEPS + 1:
		_charge.append(load(ART + "ring_charge_%d.svg" % step) as Texture2D)
		_claim.append(load(ART + "ring_claim_%d.svg" % step) as Texture2D)
	_items = {
		&"recorder": load(ART + "recorder.svg"),
		&"crate": load(ART + "crate_fossil.svg"),
		&"crate_renew": load(ART + "crate_renew.svg"),
		&"core": load(ART + "crate_renew.svg"),
		&"wreck": load(ART + "wreck.svg"),
	}


func _process(_delta: float) -> void:
	refresh()


## Finds the marks again on a new snapshot tick or match (what each frame checks).
func refresh() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or (snap.tick == _tick and snap.match_serial == _serial):
		return
	_tick = snap.tick
	_serial = snap.match_serial
	builds += 1
	_count[0] = 0
	_count[1] = 0
	if snap.mission_period != 0:
		var player: int = FogLayer.local_player_of(runner)
		_find_sites(snap, player)
		_find_items(snap)
		_find_rings(snap, player)
		_find_watch(snap, player)
		_find_routes(snap)
	queue_redraw()
	overhead.queue_redraw()


## How many marks each layer holds (0 ground, 1 overhead), and mark `index`'s texture and rect.
func mark_count(layer: int) -> int:
	return _count[layer]


func mark_texture(layer: int, index: int) -> Texture2D:
	return _tex[layer][index]


func mark_rect(layer: int, index: int) -> Rect2:
	var rects: PackedVector2Array = _rect[layer]
	return Rect2(rects[index * 2], rects[index * 2 + 1])


## The sign over each named holding building, at its row when seen, else at its last-seen record;
## the flare in the extraction area of each site with a LIVE captive left.
@warning_ignore("integer_division")
func _find_sites(snap: MatchSnapshot, player: int) -> void:
	for site: int in snap.mission_site_freed.size():
		var id: int = (
			snap.mission_site_holding[site] if site < snap.mission_site_holding.size() else 0
		)
		var at: Vector2i = _building_at(snap, player, id)
		if at.x >= 0:
			_add_anchored(1, SIGN, at, SIGN_ANCHOR * 0.5, LIFT_SIGN)
	for point: Vector2 in flare_points(snap):
		var at: Vector2i = Vector2i(point)
		_add_centred(0, FLARE, at, 1.0)
		var frame: int = (snap.tick / SMOKE_TICKS) % SMOKE_FRAMES
		_add_anchored(1, _smoke[frame], at, SMOKE_ANCHOR * 0.5, 0.0)


## Found items: lying at their place, or the carried icon over their holder.
func _find_items(snap: MatchSnapshot) -> void:
	var defs: Array[MissionItemDef] = []
	if runner.scenario != null and runner.scenario.mission != null:
		defs = runner.scenario.mission.items
	for item: int in snap.mission_item_state.size():
		var state: int = snap.mission_item_state[item]
		if state == MissionItemDef.State.LYING:
			var look: StringName = defs[item].look if item < defs.size() else &""
			var art: Texture2D = _items.get(look, _items[&"crate"])
			var at: Vector2i = Vector2i(snap.mission_item_x[item], snap.mission_item_y[item])
			_add_centred(0, art, at, 0.5)
		elif state == MissionItemDef.State.CARRIED:
			var row: int = snap.index_of(snap.mission_item_holder[item])
			if row >= 0:
				var held: Vector2i = Vector2i(snap.pos_x[row], snap.pos_y[row])
				_add_anchored(1, CARRIED, held, CARRIED_ANCHOR * 0.5, LIFT_CARRIED)


## A ring per PLANT or CLAIM target part way, on a target the player sees.
@warning_ignore("integer_division")
func _find_rings(snap: MatchSnapshot, player: int) -> void:
	var records: PackedInt32Array = snap.mission_objectives
	var stride: int = MissionLoad.Obj.STRIDE
	for objective: int in snap.mission_obj_state.size():
		var kind: int = records[objective * stride + MissionLoad.Obj.KIND]
		var plant: bool = kind == MissionObjectiveDef.Kind.PLANT
		if snap.mission_obj_state[objective] != MissionObjectiveDef.State.ACTIVE:
			continue
		if not plant and kind != MissionObjectiveDef.Kind.CLAIM:
			continue
		var counts: PackedInt32Array = (
			snap.mission_plant_progress if plant else snap.mission_claim_progress
		)
		var targets: int = Mission.PLANT_TARGETS if plant else Mission.CLAIM_TARGETS
		var ticks: int = maxi(records[objective * stride + MissionLoad.Obj.TICKS], 1)
		var group: int = records[objective * stride + MissionLoad.Obj.GROUP]
		var first: int = snap.mission_groups[
			group * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST
		]
		for target: int in mini(snap.mission_group_size[group], targets):
			var count: int = counts[objective * targets + target]
			var row: int = snap.index_of(snap.mission_member_id[first + target])
			if count <= 0 or count >= ticks or row < 0 or snap.hp[row] <= 0:
				continue
			if not FogLayer.is_seen(snap, player, snap.pos_x[row], snap.pos_y[row]):
				continue
			var art: Texture2D = (_charge if plant else _claim)[count * RING_STEPS / ticks]
			_add_centred(0, art, Vector2i(snap.pos_x[row], snap.pos_y[row]), 1.0)


## While an UNSEEN objective is ACTIVE: a watch ring round every enemy row the player sees.
func _find_watch(snap: MatchSnapshot, player: int) -> void:
	var records: PackedInt32Array = snap.mission_objectives
	var watching: bool = false
	for objective: int in snap.mission_obj_state.size():
		var kind: int = records[objective * MissionLoad.Obj.STRIDE + MissionLoad.Obj.KIND]
		watching = (
			watching
			or (
				kind == MissionObjectiveDef.Kind.UNSEEN
				and snap.mission_obj_state[objective] == MissionObjectiveDef.State.ACTIVE
			)
		)
	if not watching:
		return
	for row: int in snap.unit_id.size():
		var owner: int = snap.owner[row]
		if owner == 0 or owner == player or snap.hp[row] <= 0:
			continue
		if not FogLayer.is_seen(snap, player, snap.pos_x[row], snap.pos_y[row]):
			continue
		var sight: int = snap.type_sight[snap.type_index[row]]
		var scale: float = float(sight) / float(WATCH_TILES * World.MILLI_PER_TILE)
		_add_centred(0, WATCH, Vector2i(snap.pos_x[row], snap.pos_y[row]), scale)


## The dots of each started, unfinished route, from its current waypoint's predecessor on.
func _find_routes(snap: MatchSnapshot) -> void:
	var stride: int = MissionLoad.Route.STRIDE
	for route: int in snap.mission_route_index.size():
		var state: int = snap.mission_route_index[route]
		var count: int = snap.mission_routes[route * stride + MissionLoad.Route.COUNT]
		var index: int = state & (MissionRoutes.ROUTE_HALTED - 1)
		if state < 0 or index >= count:
			continue
		var first: int = snap.mission_routes[route * stride + MissionLoad.Route.FIRST]
		for leg: int in range(maxi(index, 1), count):
			var from: Vector2i = _tile(snap, first + leg - 1)
			var to: Vector2i = _tile(snap, first + leg)
			var steps: int = maxi(int((to - from).length()) / DOT_SPACING, 1)
			for step: int in steps:
				_add_centred(0, DOT, from + (to - from) * step / steps, 0.5)


func _tile(snap: MatchSnapshot, entry: int) -> Vector2i:
	var milli: int = World.MILLI_PER_TILE
	var tiles: PackedInt32Array = snap.mission_route_tiles
	return Vector2i(tiles[entry * 2], tiles[entry * 2 + 1]) * milli + Vector2i.ONE * (milli / 2)


## The ground points (milli-tiles) of the extraction flares: each site's extraction area centre
## while the site has a LIVE captive left; the radar marks them too (MinimapImage).
@warning_ignore("integer_division")
static func flare_points(snap: MatchSnapshot) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var stride: int = MissionLoad.Site.STRIDE
	var milli: int = World.MILLI_PER_TILE
	for site: int in snap.mission_site_freed.size():
		if not _has_live(snap, snap.mission_sites[site * stride + MissionLoad.Site.GROUP]):
			continue
		var a: int = (
			snap.mission_sites[site * stride + MissionLoad.Site.EXTRACTION]
			* MissionLoad.Area.STRIDE
		)
		var x: int = (snap.mission_areas[a] + snap.mission_areas[a + 2]) * milli / 2
		var y: int = (snap.mission_areas[a + 1] + snap.mission_areas[a + 3]) * milli / 2
		points.append(Vector2(x, y))
	return points


## Whether `group` has a LIVE member left (a captive still to bring out).
static func _has_live(snap: MatchSnapshot, group: int) -> bool:
	var first: int = snap.mission_groups[group * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST]
	for slot: int in range(first, first + snap.mission_group_size[group]):
		if snap.mission_member_state[slot] == MissionGroupDef.MemberState.LIVE:
			return true
	return false


## Where building `id` stands for `player`: its row when seen, else its last-seen record's cell;
## (-1, -1) for none or id 0.
@warning_ignore("integer_division")
func _building_at(snap: MatchSnapshot, player: int, id: int) -> Vector2i:
	if id == 0:
		return Vector2i(-1, -1)
	var row: int = snap.index_of(id)
	if row >= 0 and BuildingLayer.is_seen(snap, player, row):
		return Vector2i(snap.pos_x[row], snap.pos_y[row])
	if player < 0 or player >= snap.ghost_count.size():
		return Vector2i(-1, -1)
	var cap: int = snap.ghost_id.size() / maxi(snap.ghost_count.size(), 1)
	var milli: int = World.MILLI_PER_TILE
	for record: int in snap.ghost_count[player]:
		var at: int = player * cap + record
		if snap.ghost_id[at] == id:
			var cell: int = snap.ghost_cell[at]
			var cols: int = maxi(snap.map_cols, 1)
			return Vector2i((cell % cols) * milli + milli / 2, (cell / cols) * milli + milli / 2)
	return Vector2i(-1, -1)


func _lifted(at: Vector2i) -> Vector2:
	var lift: int = unit_layer.world_sort.relief.lift_at(at.x, at.y) if unit_layer != null else 0
	return IsoProjection.ground_to_px(at.x, at.y) - Vector2(0.0, lift)


## A mark centred on ground point `at`, its texture scaled by `scale`.
func _add_centred(layer: int, art: Texture2D, at: Vector2i, scale: float) -> void:
	var size: Vector2 = art.get_size() * scale
	_add(layer, art, _lifted(at) - size * 0.5, size)


## A mark whose `anchor` (px of the drawn texture) sits `lift` px over ground point `at`.
func _add_anchored(layer: int, art: Texture2D, at: Vector2i, anchor: Vector2, lift: float) -> void:
	_add(layer, art, _lifted(at) - Vector2(0.0, lift) - anchor, art.get_size())


func _add(layer: int, art: Texture2D, from: Vector2, size: Vector2) -> void:
	var index: int = _count[layer]
	var textures: Array = _tex[layer]
	var rects: PackedVector2Array = _rect[layer]
	if textures.size() <= index:
		textures.resize(index + 8)  # Grows a few times in a match, never per frame.
		rects.resize((index + 8) * 2)
	textures[index] = art
	rects[index * 2] = from
	rects[index * 2 + 1] = size
	_rect[layer] = rects
	_count[layer] = index + 1


func _draw() -> void:
	_draw_layer(0, self)


func _draw_layer(layer: int, canvas: CanvasItem) -> void:
	var textures: Array = _tex[layer]
	var rects: PackedVector2Array = _rect[layer]
	for index: int in _count[layer]:
		canvas.draw_texture_rect(
			textures[index], Rect2(rects[index * 2], rects[index * 2 + 1]), false
		)
