class_name MissionObjects
extends Node2D
## The mission mechanics on the map (ADR 0056 section 14, plan row P727a), from the snapshot's
## mechanics (P726, P725) and P729's art; MissionMarkers draws the area outlines and target rings.
## Three layers: this node on the ground at z 3 (with the selection rings, under the rows), its
## `shown` child over the shroud at z 5 (as MissionMarkers: the mission tells where) and its
## `overhead` child over the rows and their bars (z 31). The fog rules hold:
## - the captive sign floats over a site's holding building only once the snapshot names it
##   (`mission_site_holding`: seen, or its last-seen record, where the sign then stays, at the
##   point the ghost is drawn), until the site's captives are freed;
## - an item is drawn only once the player has found it (an unfound one is masked, state -1):
##   lying at its last place, or as the carried icon over its holder; a delivered one not at all;
## - the extraction flare (ground mark and smoke) stands in each site's extraction area while a
##   captive of the site is still to bring out (`mission_site_left`; dead ones do not count);
## - a charge or claim ring fills round a target the player sees, one of nine steps per check;
## - while an UNSEEN objective is ACTIVE, every row of its watcher that the player sees shows its
##   sight as a watch ring (P729's ring is drawn at 4 tiles and scaled by sight / 4 tiles); a
##   blacked-out building has no sight disc and no ring;
## - a started route of the player's own group (a convoy) shows its dots from its waypoint on; an
##   enemy's route never does.
## The map's decals (`MapDef.decal_looks`, the `wreck`) lie on the ground like an item, on a cell
## the player has explored, in any match (P716w).
## The marks are found again on a new snapshot tick only; a frame between draws what it holds and
## allocates nothing. A mark on a moving row (the carried icon, a watch ring) keeps the row and is
## drawn each frame at its blended point (`runner.alpha()`), as HealthBarLayer draws its bars.

const Z_GROUND: int = 3
const Z_SHOWN: int = 5
const Z_OVERHEAD: int = 31
const GROUND: int = 0
const OVERHEAD: int = 1
const SHOWN: int = 2
const ART: String = "res://assets/art/svg/missions/"
## A map decal's art scale: full size, so the wreck reads as a crashed aircraft (Michael,
## 2026-12-02); a lying item stays at half.
const DECAL_SCALE: float = 1.0
## The looks an item or a map decal may name, each to its art file under `ART`.
const ITEM_LOOKS: Dictionary[StringName, String] = {
	&"recorder": "recorder.svg",
	&"crate": "crate_fossil.svg",
	&"crate_renew": "crate_renew.svg",
	&"core": "crate_renew.svg",
	&"wreck": "wreck.svg",
}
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
## A ring shows step `count * 8 / ticks`; a target is done once `count` reaches `ticks`, so steps 0
## to 7 show and P729's ninth frame (full) is never drawn: it stays loaded for the art's set.
const RING_STEPS: int = 8
const WATCH_TILES: int = 4  ## The watch ring art's radius.
const DOT_SPACING: int = 700  ## Milli-tiles between route dots.
const LIFT_SIGN: float = 56.0  ## Px over a building's ground point for the sign's tip.
const LIFT_CARRIED: float = 30.0  ## Px over a unit's ground point for the carried icon's tip.

@export var runner: MatchRunner
## The unit layer, for its WorldSort's relief.
@export var unit_layer: UnitLayer

var builds: int = 0  ## Mark rebuilds, for the tests.
var overhead: Node2D
var shown: Node2D

var _smoke: Array[Texture2D] = []
var _charge: Array[Texture2D] = []
var _claim: Array[Texture2D] = []
var _items: Dictionary[StringName, Texture2D] = {}
## The marks of the last tick: per layer a texture and its rect (world px); `_count` per layer.
## A mark on a moving row keeps the row (`_row`, -1 for a still mark) and its offset from the row's
## lifted ground point in place of the rect's position.
var _tex: Array = [[], [], []]
var _rect: Array = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
var _row: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _count: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _moving: int = 0  ## Marks on moving rows this tick: then every frame redraws.
var _tick: int = -1
var _serial: int = -1


func _init() -> void:
	z_index = Z_GROUND
	z_as_relative = false
	overhead = Node2D.new()
	overhead.z_index = Z_OVERHEAD
	overhead.z_as_relative = false
	overhead.draw.connect(_draw_layer.bind(OVERHEAD, overhead))
	add_child(overhead)
	shown = Node2D.new()
	shown.z_index = Z_SHOWN
	shown.z_as_relative = false
	shown.draw.connect(_draw_layer.bind(SHOWN, shown))
	add_child(shown)
	for frame: int in SMOKE_FRAMES:
		_smoke.append(load(ART + "flare_smoke_f%d.svg" % frame) as Texture2D)
	for step: int in RING_STEPS + 1:
		_charge.append(load(ART + "ring_charge_%d.svg" % step) as Texture2D)
		_claim.append(load(ART + "ring_claim_%d.svg" % step) as Texture2D)
	for look: StringName in ITEM_LOOKS:
		_items[look] = load(ART + ITEM_LOOKS[look])


func _process(_delta: float) -> void:
	refresh()
	if _moving > 0:  # The rows glide between ticks: their marks follow every frame.
		queue_redraw()
		overhead.queue_redraw()


## Finds the marks again on a new snapshot tick or match (what each frame checks).
func refresh() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or (snap.tick == _tick and snap.match_serial == _serial):
		return
	_tick = snap.tick
	_serial = snap.match_serial
	builds += 1
	_count.fill(0)
	_moving = 0
	_find_decals(snap, FogLayer.local_player_of(runner))
	if snap.mission_period != 0:
		var player: int = FogLayer.local_player_of(runner)
		_find_sites(snap, player)
		_find_items(snap)
		_find_rings(snap, player)
		_find_watch(snap, player)
		_find_routes(snap, player)
	queue_redraw()
	overhead.queue_redraw()
	shown.queue_redraw()


## How many marks each layer holds (GROUND, OVERHEAD, SHOWN), and mark `index`'s texture and rect
## (a moving row's at the runner's blend now).
func mark_count(layer: int) -> int:
	return _count[layer]


func mark_texture(layer: int, index: int) -> Texture2D:
	return _tex[layer][index]


func mark_rect(layer: int, index: int) -> Rect2:
	return _rect_now(layer, index, runner.alpha() if runner != null else 1.0)


## The sign over each named holding building, at its row when seen, else at its last-seen record;
## the flare in the extraction area of each site with a LIVE captive left.
@warning_ignore("integer_division")
func _find_sites(snap: MatchSnapshot, player: int) -> void:
	for site: int in snap.mission_site_freed.size():
		if snap.mission_site_freed[site] >= 0:
			continue  # Freed: the sign has done its work.
		var id: int = (
			snap.mission_site_holding[site] if site < snap.mission_site_holding.size() else 0
		)
		var at: Vector2i = _building_at(snap, player, id)
		if at.x >= 0:
			_add_anchored(OVERHEAD, SIGN, at, SIGN_ANCHOR * 0.5, LIFT_SIGN)
	for point: Vector2 in flare_points(snap):
		var at: Vector2i = Vector2i(point)
		_add_centred(SHOWN, FLARE, at, 1.0)
		var frame: int = (snap.tick / SMOKE_TICKS) % SMOKE_FRAMES
		_add_anchored(OVERHEAD, _smoke[frame], at, SMOKE_ANCHOR * 0.5, 0.0)


## The map's decals on the cells `player` has explored, as an item lies.
@warning_ignore("integer_division")
func _find_decals(snap: MatchSnapshot, player: int) -> void:
	var map: MapDef = runner.scenario.map if runner.scenario != null else null
	if map == null or snap.map_cols == 0:
		return
	for index: int in mini(map.decal_looks.size(), map.decal_cells.size()):
		var cell: Vector2i = map.decal_cells[index]
		var cell_index: int = cell.y * snap.map_cols + cell.x
		if not FogLayer.covers(snap.fog, player) or snap.fog.is_explored(player, cell_index):
			var at: Vector2i = (
				cell * World.MILLI_PER_TILE + Vector2i.ONE * (World.MILLI_PER_TILE / 2)
			)
			_add_centred(
				GROUND, _items.get(map.decal_looks[index], _items[&"wreck"]), at, DECAL_SCALE
			)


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
			_add_centred(GROUND, art, at, 0.5)
		elif state == MissionItemDef.State.CARRIED:
			var row: int = snap.index_of(snap.mission_item_holder[item])
			if row >= 0:
				var offset: Vector2 = CARRIED_ANCHOR * 0.5 + Vector2(0.0, LIFT_CARRIED)
				_add_moving(OVERHEAD, CARRIED, row, offset, CARRIED.get_size())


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
			_add_centred(GROUND, art, Vector2i(snap.pos_x[row], snap.pos_y[row]), 1.0)


## While an UNSEEN objective is ACTIVE: a watch ring round every row of its watcher the player
## sees, but a blacked-out building's (no sight disc while the rules cut it, as FogUpdate does).
func _find_watch(snap: MatchSnapshot, player: int) -> void:
	var records: PackedInt32Array = snap.mission_objectives
	var watchers: int = 0  ## A bit per watching player.
	for objective: int in snap.mission_obj_state.size():
		var at: int = objective * MissionLoad.Obj.STRIDE
		if (
			records[at + MissionLoad.Obj.KIND] == MissionObjectiveDef.Kind.UNSEEN
			and snap.mission_obj_state[objective] == MissionObjectiveDef.State.ACTIVE
		):
			watchers |= 1 << records[at + MissionLoad.Obj.WATCHER]
	if watchers == 0:
		return
	var rules: RulesDef = runner.scenario.rules if runner.scenario != null else null
	var cut: bool = rules != null and rules.blackout_sight_cut == 1
	for row: int in snap.unit_id.size():
		var owner: int = snap.owner[row]
		if owner == player or watchers & (1 << owner) == 0 or snap.hp[row] <= 0:
			continue
		var type: int = snap.type_index[row]
		if cut and snap.type_foot_w[type] > 0 and snap.offline_until[row] > snap.tick:
			continue
		if not FogLayer.is_seen(snap, player, snap.pos_x[row], snap.pos_y[row]):
			continue
		var scale: float = float(snap.type_sight[type]) / float(WATCH_TILES * World.MILLI_PER_TILE)
		var size: Vector2 = WATCH.get_size() * scale
		_add_moving(GROUND, WATCH, row, size * 0.5, size)


## The dots of each started, unfinished route of the player's own group (a convoy), from its
## current waypoint's predecessor on; an enemy's route is never drawn (fog).
func _find_routes(snap: MatchSnapshot, player: int) -> void:
	var stride: int = MissionLoad.Route.STRIDE
	var group_stride: int = MissionLoad.Group.STRIDE
	for route: int in snap.mission_route_index.size():
		var group: int = snap.mission_routes[route * stride + MissionLoad.Route.GROUP]
		if snap.mission_groups[group * group_stride + MissionLoad.Group.OWNER] != player:
			continue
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
				_add_centred(SHOWN, DOT, from + (to - from) * step / steps, 0.5)


func _tile(snap: MatchSnapshot, entry: int) -> Vector2i:
	var milli: int = World.MILLI_PER_TILE
	var tiles: PackedInt32Array = snap.mission_route_tiles
	return Vector2i(tiles[entry * 2], tiles[entry * 2 + 1]) * milli + Vector2i.ONE * (milli / 2)


## The ground points (milli-tiles) of the extraction flares: each site's extraction area centre
## while the site has a captive left to bring out; the radar marks them too (MinimapImage).
@warning_ignore("integer_division")
static func flare_points(snap: MatchSnapshot) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var stride: int = MissionLoad.Site.STRIDE
	var milli: int = World.MILLI_PER_TILE
	for site: int in snap.mission_site_freed.size():
		if site >= snap.mission_site_left.size() or snap.mission_site_left[site] <= 0:
			continue
		var a: int = (
			snap.mission_sites[site * stride + MissionLoad.Site.EXTRACTION]
			* MissionLoad.Area.STRIDE
		)
		var x: int = (snap.mission_areas[a] + snap.mission_areas[a + 2]) * milli / 2
		var y: int = (snap.mission_areas[a + 1] + snap.mission_areas[a + 3]) * milli / 2
		points.append(Vector2(x, y))
	return points


## Where building `id` stands for `player`: its row when seen, else its last-seen record's cell;
## (-1, -1) for none or id 0.
@warning_ignore("integer_division")
func _building_at(snap: MatchSnapshot, player: int, id: int) -> Vector2i:
	if id == 0:
		return Vector2i(-1, -1)
	var row: int = snap.index_of(id)
	if row >= 0 and BuildingLayer.is_seen(snap, player, row):
		return Vector2i(snap.pos_x[row], snap.pos_y[row])
	var entry: int = GhostMemoryLayer.record_of(snap, player, id)
	if entry >= 0:
		return GhostMemoryLayer.record_point(snap, entry)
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


func _add(layer: int, art: Texture2D, from: Vector2, size: Vector2, row: int = -1) -> void:
	var index: int = _count[layer]
	var textures: Array = _tex[layer]
	var rects: PackedVector2Array = _rect[layer]
	var rows: PackedInt32Array = _row[layer]
	if textures.size() <= index:
		var room: int = maxi(8, textures.size() * 2)  # Grows a few times in a match, never per frame.
		textures.resize(room)
		rects.resize(room * 2)
		rows.resize(room)
	textures[index] = art
	rects[index * 2] = from
	rects[index * 2 + 1] = size
	rows[index] = row
	_rect[layer] = rects
	_row[layer] = rows
	_count[layer] = index + 1


## A mark of `size` on row `row`, its top-left `offset` px up and left of the row's lifted ground
## point, which the draw blends between ticks.
func _add_moving(layer: int, art: Texture2D, row: int, offset: Vector2, size: Vector2) -> void:
	_add(layer, art, offset, size, row)
	_moving += 1


## Mark `index`'s rect at blend `alpha`: a still mark's own, a moving row's from its blended point.
func _rect_now(layer: int, index: int, alpha: float) -> Rect2:
	var rects: PackedVector2Array = _rect[layer]
	var row: int = (_row[layer] as PackedInt32Array)[index]
	if row < 0:
		return Rect2(rects[index * 2], rects[index * 2 + 1])
	var snap: MatchSnapshot = runner.snapshot
	var place: Vector2 = (
		IsoProjection
		. ground_to_px(snap.prev_pos_x[row], snap.prev_pos_y[row])
		. lerp(IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row]), alpha)
	)
	if unit_layer != null and not unit_layer.world_sort.relief.flat():
		place.y -= unit_layer.world_sort.relief.lift_between(
			snap.prev_pos_x[row], snap.prev_pos_y[row], snap.pos_x[row], snap.pos_y[row], alpha
		)
	return Rect2(place - rects[index * 2], rects[index * 2 + 1])


func _draw() -> void:
	_draw_layer(GROUND, self)


func _draw_layer(layer: int, canvas: CanvasItem) -> void:
	var textures: Array = _tex[layer]
	var alpha: float = runner.alpha() if runner != null else 1.0
	for index: int in _count[layer]:
		canvas.draw_texture_rect(textures[index], _rect_now(layer, index, alpha), false)
