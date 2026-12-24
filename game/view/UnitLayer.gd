class_name UnitLayer
extends Node2D
## Draws every unit of the runner's published snapshot as a rig: a Node2D in the `WorldSort` with
## the Sprite2D children Shadow, Hull and, for a type with turret art, Turret, regions of the
## match's atlas in white (ADR 0023 section 2: the team colour is in the atlas). It only reads
## `runner.snapshot` (ADR 0012 section 3), afresh in every entry point and never kept between them:
## each frame a rig stands at prev + (cur - prev) * runner.alpha() in px, projected by
## `IsoProjection` (ADR 0023 section 1), and the hull turns toward the last direction the unit moved
## in, as a grid angle (east on the grid is 0). A frame is the nearest of 16 (`d06` faces grid +x; a
## squad has the even 8), and a region is written only when its index changes. A turret turns on its
## own toward the unit's target (`snapshot.target_row`, computed on the worker) as the target is
## drawn, at the bearing between the interpolated positions of the two rigs (ADR 0011 section 2),
## in every frame, and stands at the mount of the hull's frame; a SHOT turns it to the shot's own
## bearing at once (`TurretAim`, P896). It follows the hull while the unit has no target and stays
## where it is for the ticks in which the target is gone but not yet replaced. A rig without a
## turret (a squad) turns as a whole toward its target. The turns are view effects, never the
## World's. A type with no sheet, or an atlas that did not bake, gets a `Marker` from `_draw()`.
## Rigs are the children of the sort node and follow their unit by id: a death moves its rig into
## the pool, a new row takes a rig of its kind from the pool before it makes one (`rigs_made` stops
## growing once the pool has warmed up), a new match pools all. The pool is a hidden child of the
## layer (neither sorted nor drawn). A row whose type has a footprint is a building: no rig, ring,
## pick or unit bar (a null in every per-row list).
## A selected unit has a Ring after the Shadow, under the sprites: L-ticks on a ground diamond, of
## the sorted page (`RingSize`, UF2). The Shadow draws at z 2 and the Ring at 3, the rest in the
## sort at 10, a tanker's cargo bar at 30 (ADR 0023 section 2), so all batch. The layer keeps per
## row the hp it last saw and the clock of its last drop (`hit_time_ms`) for the bars.
## A tap picks a unit round its lifted centre (`pick_lift_px`; `UnitPick.fill`).
## An enemy rig on a tile the local player's fog hides is hidden by its `visible` flag alone
## (`is_shown`, ADR 0010 section 2): it keeps its position, heading and frame. Own rigs always show.
## Life (ADR 0027, P136): a `SHOT` of a rig with a turret kicks the turret back along the aim and
## rocks the hull with a heavy gun (`RigLife`, numbers in `life`), on child sprites only, noted in
## `ticked` for a shooter the local player sees and drawn on match time (`LifeClock`: a pause
## freezes it); the rig's own node never moves, but for a docked tanker (`DockView`, ADR 0060).
## Idle life (P140): a driving vehicle's Hull and Turret shake a fraction of a px; a standing one
## with a turret and no target looks a frame aside now and then (`RigLife`). Squads walk by
## `SquadPoses` (P142, `_walk`).

## The selection mark and the stand-in for art that is missing: files of their own (the line limit).
const Ring = preload("res://game/view/UnitRing.gd")
const Marker = preload("res://game/view/UnitMarker.gd")
const Rig = preload("res://game/view/UnitRig.gd")

## The per-row sprites of `_layers`, at PARTS * row + part; the turret is null for a type without.
const HULL: int = 0
const TURRET: int = 1
const SHADOW: int = 2
const PARTS: int = 3
const PART_NAMES: Array[StringName] = [&"hull", &"turret", &"shadow"]  ## Sheet parts, also nodes.
const DRAW_ORDER: Array[int] = [SHADOW, HULL, TURRET]  ## Also the order of a rig's nodes.
const MARKER_KIND: int = 1 << PARTS  ## A rig's kind has a bit for each part it holds, then this.
## And then this for a vehicle's damage overlays (P161): a squad never takes a vehicle's rig.
const DAMAGE_KIND: int = 1 << (PARTS + 1)
const CARGO_KIND: int = 1 << (PARTS + 2)  ## And this for a tanker's cargo bar (P84b).
const DIRECTIONS: int = 16  ## Steps of a full turn in a hull's frames (a squad has every other).
const D_EAST: int = 6  ## The frame `d06` faces grid +x, and each step is 22.5 degrees from it.
const NO_FRAME: int = -1
const RING_MIN_DP: float = 12.0  ## The smallest selection mark, before `RingSize.DIAMOND_GROW`.
const NEVER_HIT: int = -1  ## What hit_time_ms answers for a unit whose hp has not dropped.
## The life numbers when `life` is unset (ADR 0027 section 8).
const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")
## The view rect is grown by a tile before the idle life asks whether a rig is in it (ADR 0027
## section 9), so a sprite whose foot is just off the edge keeps its rumble.
const IDLE_MARGIN_PX: float = IsoProjection.HALF_W * 2.0

## How fast a hull, a turret or a squad rig turns, in radians per second.
@export var turn_rate: float = 12.0
## Row 249: on a publish frame half the rigs do their hull side next frame (`_update_rigs`). The
## match scene and the perf arena turn it on; a layer made in code works frame by frame.
@export var stagger: bool = false
@export var runner: MatchRunner
@export var camera: RtsCamera
## The sorted world the rigs stand in and the atlas they draw from. A scene shares one with the
## other layers; without one the layer makes its own, as a child.
@export var world_sort: WorldSort
## The raised rock walls (ADR 0053 A7, plan P656d3). With its flag on, each rig also holds the
## silhouettes of its Hull and Turret (`RigSilhouette`). Unset or off, a rig has none.
@export var walls: WallLayer
## Shows every enemy rig whatever the fog says: the perf arena, and tests whose subject is not fog.
@export var reveal_enemies: bool = false
## The numbers of the unit life (recoil, rock); `data/life_settings.tres` when unset.
@export var life: LifeSettings

## The frame clock in ms that stamps hit times (the frame that saw the hp drop); tests set it.
var clock: Callable = Time.get_ticks_msec
var docks: DockView = DockView.new()  ## The docked tankers (P800); the health bars read it too.

var rig_passes: int = 0  ## Full `_update_rigs` passes so far.
var still_rows: int = 0  ## Rows so far whose rig stood on its spot and was not placed again.
var row_walks: int = 0  ## Merges so far that walked every row: not the deaths alone (`_cut_rows`).
## The sub-phase stamps of the perf card (row 211 PR B), off unless the perf arena puts its own in.
var sink: PhaseMarks = PhaseMarks.new()
var _walled: PackedInt32Array = PackedInt32Array()  ## Rows by a wall or with a silhouette on.
var _walled_count: int = 0  ## How many of `_walled` the last pass wrote.
var _framing: bool = false  ## `sink` was on when this frame's `_process` began.
var _calm: RigCalm = RigCalm.new()  ## Row 274: the rigs that need nothing this frame.
var _flips: FlipStagger = FlipStagger.new()  ## Row 249: who does their hull side this frame.
var _serial: int = -1  ## match_serial the rigs were made for.
var _rows_version: int = -1  ## rows_version the rigs follow.
var _ids: PackedInt32Array = PackedInt32Array()  ## Unit id of rig `i`.
var _owners: PackedInt32Array = PackedInt32Array()  ## Owner of rig `i` as dressed (B36: a CLAIM).
var _rigs: Array[Node2D] = []  ## Null for a building.
var _cargo_rows: PackedInt32Array = PackedInt32Array()  ## Rows whose rig has a cargo bar (P893a).
var _live: int = 0  ## The rigs that are not null.
## Hull, Turret and Shadow of rig `i` at 3i, 3i + 1 and 3i + 2; null for a type without a turret.
var _layers: Array[Sprite2D] = []
var _sheets: Array[IsoSheetDef] = []  ## The sheet of row `i`, null for a type that has none.
## The frame index the hull and the turret of row `i` show, at 2i and 2i + 1 (NO_FRAME: none yet).
var _frames: PackedInt32Array = PackedInt32Array()
## The walk table of row `i` at `RigLife.WALK_INTS` * i (`RigLife.travel_step`), carried through
## `_merge` by unit id like the hit times.
var _walk: PackedInt32Array = PackedInt32Array()
## Angles are grid angles: east on the grid is 0, grid +y is a quarter turn.
var _heading: PackedFloat64Array = PackedFloat64Array()  ## Angle the hull shows now.
var _aim: PackedFloat64Array = PackedFloat64Array()  ## Where the hull turns to.
var _turret: PackedFloat64Array = PackedFloat64Array()  ## Angle the turret shows now.
var _rings: Array[Ring] = []  ## Ring of row `i`, its rig's from the first time it is selected.
var _ringed: PackedInt32Array = PackedInt32Array()  ## Rows whose ring shows.
var _rig_pool: RigPool = RigPool.new()  ## Rigs waiting for a unit, by kind, and the ones made.
## hp of row `i` as the layer last saw it, and the clock at which it last fell (NEVER_HIT for
## none). Both follow the rows by unit id like the rigs: rows compact on a death, so a plain
## resize would move a later unit's hit time onto its neighbour.
var _last_hp: PackedInt32Array = PackedInt32Array()
var _hit_ms: PackedInt64Array = PackedInt64Array()
var _hp_tick: int = -1  ## Tick of the snapshot whose hp is in _last_hp, -1 before the first.
var _only: PackedInt32Array = PackedInt32Array()  ## The rows of a merge's `_update_rigs`.
var _merged: bool = false  ## A merge since the last `_process`: its silhouettes catch up there.
var _rig_life: RigLife = RigLife.new()  ## The kicks that run now (P136).
var _poses: SquadPoses = null  ## Writes the squads' poses to their Hulls (P142), made in `_ready`.
var _shot_check: Callable = _shot_seen  ## What `note_shots` asks, made once.
var _sight: TurretSight = TurretSight.new()  ## Which shots kick: the turrets and the fog.
var _shots: TurretAim = TurretAim.new()  ## This tick's shots, to turn the turrets on (P896).
var _ring_zoom: float = 1.0  ## Camera zoom the rings are sized for.
var _damage_queue: Array[Rig] = []  ## Rigs whose overlays await a stage write, oldest first (P161).
var _follow_writes: int = 0  ## Overlay follow writes since the last `_write_damage`.
var _dp_px: float = UiScale.base_px_per_dp()  ## Base px per dp: start, selection, resize.


func _ready() -> void:
	if world_sort == null:
		world_sort = WorldSort.new()
		world_sort.runner = runner
		add_child(world_sort)
	_rig_pool.root = Node2D.new()
	_rig_pool.root.name = "Pool"
	_rig_pool.root.visible = false
	add_child(_rig_pool.root)
	if life == null:
		life = DEFAULT_LIFE
	_rig_life.setup(life)
	_poses = SquadPoses.new(world_sort, _rig_life)
	if runner != null:
		runner.ticked.connect(_on_ticked)
	get_viewport().size_changed.connect(_resize_rings)
	_sync_rigs()


func _process(delta: float) -> void:
	_framing = sink.on
	if _framing:
		sink.mark(PhaseMarks.UNIT_SYNC)
	var snap: MatchSnapshot = _sync_rigs()
	if snap != null:
		_update_rigs(snap, delta)
		if _framing:
			sink.mark(PhaseMarks.UNIT_UPDATED)
		RigSilhouette.catch_up(_rigs, snap, walls, _walled, _walled_count if _merged else 0)
		_merged = false
		if _framing:
			sink.mark(PhaseMarks.UNIT_CATCH_UP)
		_kick_rigs(snap)
		if _framing:
			sink.mark(PhaseMarks.UNIT_KICK)
		_write_damage()
		if _framing:
			sink.mark(PhaseMarks.UNIT_DAMAGE)
		TankerCargo.follow_all(snap, _rigs, _cargo_rows, _dp_px, camera, world_sort)
		if not _ringed.is_empty() and camera.zoom.x != _ring_zoom:
			_refresh_rings(snap)
		if _framing:
			sink.mark(PhaseMarks.UNIT_END)
	_framing = false


## The rigs, one for each row that is not a building.
func rig_count() -> int:
	return _live


## The rigs made since the layer began, one for each unit that found none of its kind in the pool.
func rigs_made() -> int:
	return _rig_pool.made


## The life sprite writes so far: one for each position the recoil set (ADR 0027 section 9's hook).
func life_writes() -> int:
	return _rig_life.writes


## The kicks that run now, the rigs that are off their rest (a test hook). No sync.
func kick_count() -> int:
	return _rig_life.count()


## The rig of unit row `row`, null for a building or a row out of range. No sync.
func rig(row: int) -> Node2D:
	return _rigs[row] if row >= 0 and row < _rigs.size() else null


## The grid angles (radians, east on the grid 0) that the hull and the turret of row `row` show now:
## the eased ones, whose 16 steps are the frames. No sync.
func heading(row: int) -> float:
	return _heading[row] if row >= 0 and row < _heading.size() else 0.0


func turret_angle(row: int) -> float:
	return _turret[row]


## The rigs shown and inside `view` (world px) now: what the perf card counts as drawn.
func count_in(view: Rect2) -> int:
	return UnitPick.count_in(_rigs, view)


## Brings the rigs, the hp last seen and the hit times up to `runner.snapshot`, the sync that
## the frame, `set_selected`, `unit_screen_position` and `fill_pick_snapshot` start with. Call it
## once before a loop over `hit_time_ms` and `is_ringed`, which do not sync themselves (they
## answer as the last entry point left them; a synced accessor would cost 150 syncs a frame).
## Only the rigs of rows made or claimed here are placed at once; kept rows hold last frame's place.
func sync_rows() -> void:
	_sync_rigs()


## The frame clock (`clock`, ms) at which unit row `row` last lost hp, as seen between two
## snapshots, or NEVER_HIT. A health bar shows for a few seconds after it (STYLE.md "Health bars").
## No sync (see `sync_rows`): a caller that loops over rows of a snapshot that may be newer than
## the last frame (inside `ticked`, or in a layer that runs before this one) calls it first.
func hit_time_ms(row: int) -> int:
	return _hit_ms[row] if row >= 0 and row < _hit_ms.size() else NEVER_HIT


## The hit times of every row (`hit_time_ms` without the call), for a pass over all rows.
func hit_times() -> PackedInt64Array:
	return _hit_ms


## Fills `mask`, sized to `count`, with 1 for each row whose ring shows (`is_ringed`), else 0.
func fill_ring_mask(mask: PackedByteArray, count: int) -> void:
	UnitPick.fill_mask(mask, count, _ringed)


## Whether unit row `row` is in the selection as last given to `set_selected`.
func is_ringed(row: int) -> bool:
	return row >= 0 and row < _rings.size() and _rings[row] != null and _rings[row].visible


## Where the bar of unit row `row` stands above its ground point: the top of its frame, the
## `bar_lift_px` of its type's sheet (world px at zoom 1), the default of its class without a sheet.
## Read from the snapshot's type table at the call, so it needs no sync; 0 for a row out of range.
func bar_lift_px(row: int) -> float:
	return UnitPick.bar_lift_px(runner.snapshot if runner != null else null, world_sort, row)


## Whether unit row `row` of `runner.snapshot` is drawn (`UnitPick.is_shown`).
func is_shown(row: int) -> bool:
	return UnitPick.is_shown(runner, reveal_enemies, row)


## Where unit row `index` is on screen, in base px (a building's row: its footprint centre).
func unit_screen_position(index: int) -> Vector2:
	_sync_rigs()
	return camera.world_to_screen(UnitPick.row_position(self, runner, _rigs, index))


## The world px point a tap picks unit `id` at: its rig's place raised by the sheet's centre lift,
## the point `UnitPick.fill` gives the Picker (ADR 0048 section 13.3). `Vector2.INF` when this layer
## shows no rig for it: gone, fogged, a building or a flyer (`AirLayer.tap_point`). No allocation.
func tap_point(id: int) -> Vector2:
	var snap: MatchSnapshot = _sync_rigs()
	var row: int = snap.index_of(id) if snap != null else -1
	if row < 0 or row >= _rigs.size() or _rigs[row] == null or not is_shown(row):
		return Vector2.INF
	return UnitPick.tap_point(snap, row, _rigs[row] as Rig, _sheets[row])


## Rings exactly the units in `ids` at once. Unknown ids are skipped.
func set_selected(ids: PackedInt32Array) -> void:
	var snap: MatchSnapshot = _sync_rigs()
	if snap == null:
		return
	var player: int = FogLayer.local_player_of(runner)
	for row: int in _ringed:
		_rings[row].visible = false
		TankerCargo.show_bar((_rigs[row] as Rig).cargo, false)
	_ringed.clear()
	for id: int in ids:
		var row: int = snap.index_of(id)
		if row < 0 or _rigs[row] == null:  # An unknown id, or a building: no ring.
			continue
		if _rings[row] == null:
			_rings[row] = (_rigs[row] as Rig).made_ring()
		_rings[row].visible = true
		_ringed.append(row)
		TankerCargo.show_bar((_rigs[row] as Rig).cargo, snap.owner[row] == player)  # Never an enemy's.
	_dp_px = UiScale.base_px_per_dp()
	_refresh_rings(snap)


## Fills `snap` for the Picker with every unit in row order (`UnitPick.fill`).
func fill_pick_snapshot(snap: PickSnapshot, min_radius_px: float) -> void:
	var source: MatchSnapshot = _sync_rigs()
	UnitPick.fill(snap, source, self, _rigs, _sheets, min_radius_px)


## Reads `runner.snapshot` afresh and brings the rigs up to it: all new for another match_serial,
## merged by unit id when rows_version changed (the new and claimed rigs placed, `_merge`). Returns
## the snapshot, null while there is none.
func _sync_rigs() -> MatchSnapshot:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return null
	world_sort.sync()  # The atlas of the match, before any rig is dressed from it.
	var new_match: bool = snap.match_serial != _serial
	if new_match or snap.rows_version != _rows_version:
		if new_match:
			_clear_rigs()
		_serial = snap.match_serial
		_rows_version = snap.rows_version
		if not _cut_rows(snap):
			_merge(snap)
			row_walks += 1
			_cargo_rows = TankerCargo.rows_of(_rigs)  # The rigs moved: list the tankers' again.
		_merged = true
	if _framing:
		sink.mark(PhaseMarks.UNIT_HITS)
	if snap.tick != _hp_tick:
		_note_hits(snap)
	if _framing:
		sink.mark(PhaseMarks.UNIT_BEGIN)
	return snap


func _clear_rigs() -> void:
	for node: Node2D in _rigs:
		if node != null:
			_pool_rig(node)
	_ids.clear()
	_owners.clear()
	_rigs.clear()
	_live = 0
	_layers.clear()
	_sheets.clear()
	_frames.clear()
	_walk.clear()
	_rings.clear()
	_ringed.clear()
	_heading.clear()
	_aim.clear()
	_turret.clear()
	_last_hp.clear()
	_hit_ms.clear()
	_hp_tick = -1
	_flips.clear()


## When rows only went (`RowDrops`), takes them out in place and says so: what `_merge` would leave.
func _cut_rows(snap: MatchSnapshot) -> bool:
	var gone: PackedInt32Array = RowDrops.find(_ids, _owners, snap)
	if gone.is_empty():
		return false
	for row: int in gone:
		_drop_rig(row)
	RowDrops.cut_units(self, gone)
	return true


## Makes the rigs the rows of `snap` by a merge walk over the ascending ids: a unit still there
## keeps its rig (position, heading, ring) unless claimed (a new rig, facing as it was, B36), one
## gone loses it, a new one gets a rig at its position, heading 0, no ring, its hp, no hit.
func _merge(snap: MatchSnapshot) -> void:
	var ids: PackedInt32Array = snap.unit_id
	var types: PackedInt32Array = snap.type_index
	var count: int = ids.size()
	var old_ids: PackedInt32Array = _ids
	var old_count: int = old_ids.size()
	var rigs: Array[Node2D] = []
	var layers: Array[Sprite2D] = []
	var sheets: Array[IsoSheetDef] = []
	var frames: PackedInt32Array = PackedInt32Array()
	var walk: PackedInt32Array = PackedInt32Array()
	var rings: Array[Ring] = []
	var ringed: PackedInt32Array = PackedInt32Array()
	var heading: PackedFloat64Array = PackedFloat64Array()
	var aim: PackedFloat64Array = PackedFloat64Array()
	var turret: PackedFloat64Array = PackedFloat64Array()
	var last_hp: PackedInt32Array = PackedInt32Array()
	var hit_ms: PackedInt64Array = PackedInt64Array()
	var claimed: PackedInt32Array = PackedInt32Array()  # Rows dressed anew for a new owner (B36).
	var fresh: PackedInt32Array = PackedInt32Array()  # Rows given a rig now.
	rings.resize(count)
	heading.resize(count)
	aim.resize(count)
	turret.resize(count)
	last_hp.resize(count)
	hit_ms.resize(count)
	var owed: PackedByteArray = PackedByteArray()  # A kept rig keeps what it owes (row 249).
	owed.resize(count)
	var old: int = 0
	for row: int in count:
		while old < old_count and old_ids[old] < ids[row]:
			_drop_rig(old)
			old += 1
		if old < old_count and old_ids[old] == ids[row] and _owners[old] != snap.owner[row]:
			_drop_rig(old)  # Claimed (`Mission.CLAIMED`): the same id, a new owner, a new rig (B36).
			heading[row] = _heading[old]
			aim[row] = _aim[old]
			turret[row] = _turret[old]
			claimed.append(row)
			old += 1
		if old < old_count and old_ids[old] == ids[row]:
			rigs.append(_rigs[old])
			for part: int in PARTS:
				layers.append(_layers[old * PARTS + part])
			sheets.append(_sheets[old])
			frames.append_array(_frames.slice(old * 2, old * 2 + 2))
			walk.append_array(_walk.slice(old * RigLife.WALK_INTS, (old + 1) * RigLife.WALK_INTS))
			heading[row] = _heading[old]
			aim[row] = _aim[old]
			turret[row] = _turret[old]
			rings[row] = _rings[old]
			last_hp[row] = _last_hp[old]
			hit_ms[row] = _hit_ms[old]
			owed[row] = _flips.owed[old] if old < _flips.owed.size() else 0
			if rings[row] != null and rings[row].visible:
				ringed.append(row)
			old += 1
		else:
			var node: Node2D = null  # A building or a flyer has no rig, keeps the stride.
			if WorldSort.is_rigless(snap, types[row]):
				layers.resize(layers.size() + PARTS)
				sheets.append(null)
				frames.append_array([NO_FRAME, NO_FRAME])
				walk.append_array([0, 0, -1, 0, 0])
			else:
				node = _new_rig(snap, row, layers, sheets, frames)
				var stride: int = sheets[row].stride_milli if sheets[row] != null else 0
				walk.append_array([0, 0, -1, LifeClock.pick(ids[row], 0, stride), 0])
				world_sort.add_child(node)  # Other nodes of the sort stand beside it.
				fresh.append(row)
				rings[row] = (node as Rig).ring  # A pooled rig brings its hidden Ring, if it has one.
			rigs.append(node)
			last_hp[row] = snap.hp[row]
			hit_ms[row] = NEVER_HIT
	while old < old_count:
		_drop_rig(old)
		old += 1
	_ids = ids.duplicate()  # Not the snapshot's own array: _clear_rigs() writes it.
	_owners = snap.owner.duplicate()
	_rigs = rigs
	_live = rigs.size() - rigs.count(null)
	_layers = layers
	_sheets = sheets
	_frames = frames
	_walk = walk
	_rings = rings
	_ringed = ringed
	_heading = heading
	_aim = aim
	_turret = turret
	_last_hp = last_hp
	_hit_ms = hit_ms
	_flips.owed = owed
	_walled.resize(count)
	for row: int in claimed:  # A new rig faces d06: turn it to the heading the unit had.
		_show_hull(row, snap.owner[row])  # A claimed row is a vehicle: it has a rig and a sheet.
		if _layers[row * PARTS + TURRET] != null:
			_show_turret(row, snap.owner[row])
	if not fresh.is_empty():  # Only these; the frame's pass places the rest (P211).
		_only = fresh
		_update_rigs(snap, 0.0)
		_only = PackedInt32Array()


## Stamps the clock on every row whose hp is lower than the layer last saw it, and remembers the
## new hp. A drop between two snapshots is the hit: it covers every tick since the last frame, and
## damage from any source (a hitscan shot now, a shell that lands later).
func _note_hits(snap: MatchSnapshot) -> void:
	_hp_tick = snap.tick
	var hp: PackedInt32Array = snap.hp
	var last_hp: PackedInt32Array = _last_hp
	if hp == last_hp:
		return  # No row lost or gained hp: nothing to note (a whole-array compare, P211).
	var hit_ms: PackedInt64Array = _hit_ms
	var now: int = NEVER_HIT
	for row: int in hp.size():
		if hp[row] != last_hp[row]:
			if hp[row] < last_hp[row]:
				if now == NEVER_HIT:
					now = clock.call()
				hit_ms[row] = now
			_note_stage(snap, row)
			last_hp[row] = hp[row]


## Notes the damage stage of vehicle row `row` after its hp changed (P161), queueing the write.
func _note_stage(snap: MatchSnapshot, row: int) -> void:
	var rig: Rig = _rigs[row] as Rig
	if rig != null and rig.damage != null:
		var max_hp: int = snap.type_max_hp[snap.type_index[row]]
		rig.damage.want = VehicleDamage.stage_of(snap.hp[row], max_hp, life.vehicle_stage_percent)
		_queue_damage(rig)


## Queues `rig` for a stage write when it shows another stage than it wants and is shown (a hidden
## enemy writes nothing; it is queued again when it turns visible).
func _queue_damage(rig: Rig) -> void:
	var parts: VehicleDamage.Parts = rig.damage
	if parts.want != parts.shown and not parts.queued and rig.visible:
		parts.queued = true
		_damage_queue.append(rig)


## Writes the queued stage changes, oldest first, while the next one's cost fits what is left of the
## vehicles' share of `damage_writes_per_frame` after this frame's follow writes (never deferred).
func _write_damage() -> void:
	var left: int = life.damage_writes_per_frame - life.damage_building_writes - _follow_writes
	_follow_writes = 0
	while not _damage_queue.is_empty():
		var rig: Rig = _damage_queue[0]
		var parts: VehicleDamage.Parts = rig.damage
		if rig.visible and parts.want != parts.shown:
			var cost: int = VehicleDamage.cost(parts.shown, parts.want, life.damage_loose)
			if cost > left:
				break
			left -= cost
			_rig_life.writes += VehicleDamage.apply(
				parts, world_sort, parts.want, life.damage_loose
			)
		parts.queued = false
		_damage_queue.remove_at(0)


func _drop_rig(old: int) -> void:
	if _rigs[old] != null:
		_pool_rig(_rigs[old])


## Takes `node` out of the sort and into the pool of its kind, under the hidden pool node. A Ring it
## has stays, hidden, for the next unit of the rig.
func _pool_rig(node: Node2D) -> void:
	var rig: Rig = node as Rig
	world_sort.release(rig)
	if rig.damage != null and rig.damage.queued:
		rig.damage.queued = false
		_damage_queue.erase(rig)
	if rig.ring != null:
		rig.ring.visible = false
	_rig_pool.put(rig)


## The rig of unit row `row` of `snap`, facing east (`d06`): one of its kind from the pool, or a new
## one, with the children Shadow, Hull and Turret on the atlas, where the sheet has the part, and a
## Marker where there is no art. It appends the sprites (null for a missing part) to `layers`, its
## sheet to `sheets` and its frames to `frames`. The Shadow draws at z 2, under the rings and the
## fog, and the rest at the sort's z (a tanker's cargo bar at 30).
func _new_rig(
	snap: MatchSnapshot,
	row: int,
	layers: Array[Sprite2D],
	sheets: Array[IsoSheetDef],
	frames: PackedInt32Array
) -> Node2D:
	var type: int = snap.type_index[row]
	var owner_id: int = snap.owner[row]
	var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
	var kind: int = RigPool.kind_of(
		sheet, snap.type_armour[type], snap.type_harvest[type], world_sort
	)
	var rig: Rig = _rig_pool.take(kind)
	if rig == null:
		rig = _make_rig(kind)
	rig.name = "Unit%d" % snap.unit_id[row]
	var hull_base: int = -1
	for part: int in DRAW_ORDER:
		if rig.sprites[part] != null:
			world_sort.dress(rig.sprites[part], sheet, PART_NAMES[part])
			var base: int = world_sort.show_frame(
				rig.sprites[part], sheet, PART_NAMES[part], D_EAST, owner_id
			)
			hull_base = base if part == HULL else hull_base
	_poses.dress(rig.pose, sheet, hull_base, owner_id)
	if rig.damage != null:  # Out of the pool or new: the scales of this type, the stage of now.
		VehicleDamage.dress(
			rig.damage, world_sort, rig.sprites[HULL], sheet, snap.unit_id[row], owner_id
		)
		rig.damage.want = VehicleDamage.stage_of(
			snap.hp[row], snap.type_max_hp[type], life.vehicle_stage_percent
		)
		_queue_damage(rig)
	TankerCargo.clear(rig.cargo)
	if rig.silhouette != null:
		rig.silhouette.reset()  # Out of the pool: its cell is read again, the sprites hide.
	rig.lift_to(0)  # A rig out of the pool may stand on high ground still.
	rig.turret_kick = Vector2.ZERO  # A rig out of the pool may have been kicked, shaken or turned.
	rig.hull_kick = Vector2.ZERO
	rig.brace = DeployView.NONE
	rig.rest_x = -1
	rig.calm_to = -1.0
	rig.idle.reset()
	rig.idle.turns = rig.sprites[TURRET] != null and sheet.counts[TURRET] == DIRECTIONS
	if rig.sprites[HULL] != null:
		rig.sprites[HULL].position = Vector2.ZERO
	if rig.sprites[TURRET] != null:
		rig.sprites[TURRET].position = sheet.mount(D_EAST) * WorldSort.ART_SCALE
	if rig.marker != null:
		rig.marker.colour = world_sort.mid_colour(owner_id)
		rig.marker.radius = IsoProjection.ellipse_px(snap.type_selection_radius[type]).x
		rig.marker.queue_redraw()
	layers.append_array(rig.sprites)
	sheets.append(sheet)
	frames.append_array([D_EAST, D_EAST])
	return rig


## A new rig with the children of `kind` (`RigPool.make`); a seam the old reference overrides.
func _make_rig(kind: int) -> Rig:
	return _rig_pool.make(kind, world_sort, walls)


func _resize_rings() -> void:  # dp changes with the window.
	_dp_px = UiScale.base_px_per_dp()
	var snap: MatchSnapshot = _sync_rigs()
	if snap != null:
		_refresh_rings(snap)


## A dp size divided by the zoom is world px, so rings are sized again when the zoom changes.
func _refresh_rings(snap: MatchSnapshot) -> void:
	if _ringed.is_empty():
		return
	_ring_zoom = camera.zoom.x
	var unit: float = _dp_px / _ring_zoom
	var types: PackedInt32Array = snap.type_index
	for row: int in _ringed:
		var semi: float = RingSize.semi_px(world_sort.sheet(snap.type_ids[types[row]]), unit)
		RingSize.apply(_rings[row], semi, unit, world_sort, snap.owner[row])


## The frame index (`d<NN>`) of grid angle `angle` among the `counts` frames of a part: `d06` faces
## angle 0 and each step is a full turn over 16 (a squad's 8 frames are the even ones).
@warning_ignore("integer_division")
static func frame_of(angle: float, counts: int) -> int:
	return posmod(roundi(angle * counts / TAU) * (DIRECTIONS / counts) + D_EAST, DIRECTIONS)


## Places the rigs and turns what they show. Allocates nothing: it only sets properties.
func _update_rigs(snap: MatchSnapshot, delta: float) -> void:
	var only: PackedInt32Array = _only  # A merge's: just its new rows, and `_shots` is kept.
	var whole: bool = only.is_empty()
	rig_passes += int(whole)
	var alpha: float = runner.alpha()
	var step: float = turn_rate * delta
	var prev_x: PackedInt32Array = snap.prev_pos_x
	var prev_y: PackedInt32Array = snap.prev_pos_y
	var cur_x: PackedInt32Array = snap.pos_x
	var cur_y: PackedInt32Array = snap.pos_y
	var types: PackedInt32Array = snap.type_index
	var speeds: PackedInt32Array = snap.type_speed
	var targets: PackedInt32Array = snap.target
	var target_rows: PackedInt32Array = snap.target_row
	var ids: PackedInt32Array = snap.unit_id
	var rigs: Array[Node2D] = _rigs
	var layers: Array[Sprite2D] = _layers
	# The fog hides an enemy rig on a tile the local player does not see. The tile is the one of
	# the unit's position in this tick (`snapshot.cell_of`), so the flag changes per tick.
	var owners: PackedInt32Array = snap.owner
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts: PackedInt32Array = fog.visible
	var counts_at: int = (player - 1) * fog.cells
	# Idle life (P140): the view rect, grown by a tile, and the clock that never goes back.
	var view: Rect2 = Rect2()  # Without a camera nothing is in view.
	if camera != null:
		view = camera.visible_world_rect().grow(IDLE_MARGIN_PX)
	var idle_ms: float = _rig_life.idle_clock(snap, alpha)
	var armours: PackedInt32Array = snap.type_armour
	var orders: PackedInt32Array = snap.order
	var reduced: bool = life.reduced
	var cells: PackedInt32Array = snap.deploy_cell  # P863: only a deploying row asks DeployView.
	var readies: PackedInt32Array = snap.ready_tick
	var field: ReliefField = world_sort.relief
	var lifting: bool = not field.flat()
	docks.begin(snap, world_sort, player, idle_ms, life, reveal_enemies)
	var docking: PackedByteArray = docks.touched  # P893a: only these rows ask the docks.
	_poses.begin(snap.tick, alpha, idle_ms, _walk, ids, targets)
	var no_shots: bool = _shots.is_empty()  # Most frames: no bearing to look up per turret.
	# The stagger (row 249): on a publish frame half the rigs skip their idle, silhouette, heading,
	# hull and brace and do them next frame (`FlipStagger`); all else, aim and pose too, never waits.
	if whole:
		_flips.begin(stagger, snap.tick, delta)
	if _framing and whole:
		sink.mark(PhaseMarks.UNIT_LOOP)
	var kept: int = 0
	var cover: int = walls.cover_version() if walls != null else -1
	var walled: int = 0
	var calm: bool = whole and _calm.begin(view, field, cover, fogged, player, life, idle_ms)
	var panned: bool = _calm.panned
	var skips: int = _flips.skips
	var owed: PackedByteArray = _flips.owed
	var calm_rows: int = 0
	_shots.wake(snap, rigs)
	for index: int in rigs.size() if whole else only.size():
		var row: int = index if whole else only[index]
		var node: Node2D = rigs[row]
		if node == null:
			continue  # A building: BuildingLayer draws it.
		var rig: Rig = node as Rig
		if idle_ms < rig.calm_to:  # Nothing was left to do for it: does all that still stand?
			var on: bool = calm and cur_x[row] == rig.rest_x and cur_y[row] == rig.rest_y
			on = on and prev_x[row] == cur_x[row] and prev_y[row] == cur_y[row] and cells[row] == 0
			on = on and targets[row] == 0 and target_rows[row] < 0 and docking[row] == 0
			if on and panned:
				on = view.has_point(rig.rest_at) == rig.calm_in_view
			if on and fogged and owners[row] != player:
				on = (counts[counts_at + rig.calm_cell] > 0) == rig.calm_shown
			if on:
				if skips >= 0:  # What it owes is kept as `FlipStagger.take` would.
					owed[row] = int((row & 1) == skips) if skips < 2 else 1 - owed[row]
				elif owed[row] != 0:
					owed[row] = 0
				if rig.calm_walks:
					_walk[row * RigLife.WALK_INTS + RigLife.W_TICK] = snap.tick
				calm_rows += 1
				continue
			rig.calm_to = -1.0
		var flip: int = _flips.take(row) if whole else FlipStagger.RUN
		var skip: bool = flip == FlipStagger.SKIP  # This rig's hull side waits for the next frame.
		var row_step: float = (
			step + (turn_rate * _flips.catch_up_s if flip == FlipStagger.CATCH_UP else 0.0)
		)
		var moved_x: int = cur_x[row] - prev_x[row]
		var moved_y: int = cur_y[row] - prev_y[row]
		var still: bool = moved_x == 0 and moved_y == 0
		var at: Vector2
		var lift: int = 0
		var rests: bool = still and docking[row] == 0
		var there: bool = rests and rig.rest_x == cur_x[row] and rig.rest_y == cur_y[row]
		if there and rig.rest_field == field:
			at = rig.rest_at  # It stands where the last frame put it: nothing to project or lift.
			lift = rig.lift if lifting else 0
			kept += 1
		else:
			var from: Vector2 = IsoProjection.ground_to_px(prev_x[row], prev_y[row])
			var to: Vector2 = IsoProjection.ground_to_px(cur_x[row], cur_y[row])
			at = from.lerp(to, alpha)
			if docking[row] != 0:
				at += docks.offset_px(row, at)
			if lifting:  # A standing rig reads its last lift again (P893a).
				lift = rig.lift_between(
					field, prev_x[row], prev_y[row], cur_x[row], cur_y[row], alpha
				)
				if rig.lift_to(lift):
					RigShadow.show(world_sort, node, _sheets[row], _heading[row], owners[row])
			var sorted_at: Vector2 = at + Vector2(0.0, Relief.pad_px(lift)) if lift > 0 else at
			if node.position != sorted_at:
				node.position = sorted_at
			if rests:
				rig.rest(cur_x[row], cur_y[row], field, at, skip)
			elif rig.rest_x != -1:
				rig.rest_x = -1  # It left: one write, not one in every frame it drives.
		var fold: int = DeployView.NONE  # P863: the brace step, or HIDDEN; on the idle clock.
		if cells[row] > 0 and readies[row] > 0:
			fold = DeployView.hull_step(snap, row, idle_ms, life)
		var shown: bool = fold != DeployView.HIDDEN
		if fogged and owners[row] != player:
			shown = shown and counts[counts_at + snap.cell_of(cur_x[row], cur_y[row])] > 0
		if node.visible != shown:
			node.visible = shown
			if shown and rig.damage != null:
				var seen: VehicleDamage.Parts = rig.damage
				if seen.stale:  # Turned while hidden: placed at the frame of now, never deferred.
					var placed: int = VehicleDamage.place(seen, life.damage_loose)
					_follow_writes += placed
					_rig_life.writes += placed
				_queue_damage(rig)  # A stage that changed meanwhile.
		var sil: RigSilhouette = rig.silhouette
		if sil != null and cover >= 0 and (not skip or _merged):  # Else its look waits too.
			var ask: bool = sil.cover != cover or (not there and sil.tick != snap.tick)
			if ask and not skip:
				sil.look(snap, row, walls)  # It came to another cell, or the walls are new.
			if sil.near or sil.on or (ask and skip):  # The others have nothing to show, hide or read.
				_walled[walled] = row
				walled += 1
				if not skip:
					sil.step(snap, row, walls, shown and lift == 0)
		var seen: int = target_rows[row]
		var turret: Sprite2D = layers[row * PARTS + TURRET]
		var bearing: float = 0.0  # To the target as drawn, from rig to rig, on the grid.
		if seen >= 0 and still and cur_x[seen] == prev_x[seen] and cur_y[seen] == prev_y[seen]:
			bearing = atan2(float(cur_y[seen] - cur_y[row]), float(cur_x[seen] - cur_x[row]))
		elif seen >= 0:
			bearing = atan2(
				lerpf(prev_y[seen], cur_y[seen], alpha) - lerpf(prev_y[row], cur_y[row], alpha),
				lerpf(prev_x[seen], cur_x[seen], alpha) - lerpf(prev_x[row], cur_x[row], alpha)
			)
		# What a tick's pair gives the hull (the aim it moved to, a squad's step of the walk and its
		# pose) is taken in every frame, also by a rig whose writes wait: no tick's input is lost.
		# A unit that stood still last tick keeps its heading. So does one that moved under half a
		# full step: the step onto its goal is an integer remainder and can point anywhere.
		var moved: int = 0 if still else moved_x * moved_x + moved_y * moved_y
		var walking: bool = false
		if not still:
			var speed: int = speeds[types[row]]
			walking = 4 * moved >= speed * speed
		if walking:
			_aim[row] = atan2(float(moved_y), float(moved_x))
		if docking[row] != 0:
			_aim[row] = docks.heading(row, _aim[row])  # Side-on at the bay; as it was otherwise.
		if fold >= 0:
			_aim[row] = DeployView.heading_rad(life)  # An HQ vehicle turns to set up.
		var posed: RigLife.Pose = rig.pose
		if posed.quarter > 0:  # A squad with poses (P142).
			var hull: Sprite2D = layers[row * PARTS + HULL]
			if _poses.step(
				row, posed, rig.idle, hull, moved, walking, shown and view.has_point(at)
			):
				rig.touch()
		var on_hull: bool = _turret[row] == _heading[row]  # Before the hull turns.
		if not skip:
			var stands: bool = (  # A vehicle that stood still with no target is idle.
				moved == 0
				and targets[row] == 0
				and armours[types[row]] != World.Armour.INFANTRY
				and not reduced
			)
			# A vehicle that drove half a step or more last tick on an order rumbles (P140b); one pushed
			# with no order (after it arrives) and a creep under half a step neither drive nor stand.
			var drives: bool = (
				walking
				and orders[row] != World.Order.IDLE
				and armours[types[row]] != World.Armour.INFANTRY
				and not reduced
			)
			var idle: RigLife.Idle = rig.idle
			if stands or drives or idle.live:  # A rig that is at rest and fires is not asked.
				var changed: int = _rig_life.idle_step(
					idle, ids[row], idle_ms, stands, drives, shown and view.has_point(at)
				)
				if changed != 0:
					_apply_idle(row, changed, owners[row])
			if seen >= 0 and turret == null and not (walking and orders[row] == World.Order.ATTACK):
				_aim[row] = bearing  # The whole rig faces its target, but walks to an ordered one.
			if _heading[row] != _aim[row]:
				# Not rotate_toward: after a turn through +-PI it ends at the aim +- TAU, never equal.
				var turn: float = angle_difference(_heading[row], _aim[row])
				_heading[row] = (
					_aim[row] if absf(turn) <= row_step else _heading[row] + signf(turn) * row_step
				)
				_show_hull(row, owners[row])
			var braced: int = fold if fold >= 0 and _heading[row] == _aim[row] else DeployView.NONE
			if braced != rig.brace:
				_show_brace(row, owners[row], braced)
			if whole and no_shots and rests and seen < 0 and targets[row] == 0 and cells[row] == 0:
				if _heading[row] == _aim[row] and (turret == null or _turret[row] == _heading[row]):
					var cell: int = snap.cell_of(cur_x[row], cur_y[row])
					_calm.settle(rig, shown, cell)
		if turret == null:
			continue
		# The turret follows the hull while there is no target, and eases to the bearing of one.
		# A target that is gone but still held (`target` not yet replaced by the sim) leaves it.
		var want: float = _heading[row]
		if seen >= 0:
			want = bearing
		elif targets[row] != 0:
			want = _turret[row]
		var fired: float = NAN if no_shots else _shots.bearing(ids[row])  # A shot: the barrel (P896).
		# A turret that sits on the hull and follows it turns as far as the hull did (a rig that
		# caught up turned two frames at once); one that aims at a target, or trails, keeps its step.
		var turn_by: float = row_step if on_hull and seen < 0 and targets[row] == 0 else step
		var reach: float = turn_by if is_nan(fired) else INF
		want = want if is_nan(fired) else fired
		if _turret[row] != want:
			var swing: float = angle_difference(_turret[row], want)
			_turret[row] = want if absf(swing) <= reach else _turret[row] + signf(swing) * turn_by
			_show_turret(row, owners[row])
	still_rows += kept + calm_rows
	_calm.rows += calm_rows
	_walled_count = walled
	if whole:
		_shots.clear()


## Shows the hull frame (and its shadow's) of row `row`'s heading, and the turret at that frame's
## mount. A region is written only when the frame index changed.
func _show_hull(row: int, owner_id: int) -> void:
	var sheet: IsoSheetDef = _sheets[row]
	if sheet == null:
		return
	var dir: int = frame_of(_heading[row], sheet.counts[HULL])  # The hull is the first part.
	if dir == _frames[row * 2]:
		return
	_frames[row * 2] = dir
	var at: int = row * PARTS
	var rig: Rig = _rigs[row] as Rig
	rig.touch()  # The Hull's frame and the Turret's mount change.
	_poses.turn(rig.pose, _layers[at + HULL], sheet, dir, owner_id)
	if rig.damage != null:  # The overlays follow the hull's frame (P161).
		var followed: int = VehicleDamage.follow(rig.damage, dir, life.damage_loose, rig.visible)
		_follow_writes += followed
		_rig_life.writes += followed
	RigShadow.show(world_sort, rig, sheet, _heading[row], owner_id)
	if _layers[at + TURRET] != null:  # On its mount, off it by the recoil and the shake that run.
		_layers[at + TURRET].position = (
			sheet.mount(dir) * WorldSort.ART_SCALE + rig.turret_kick + rig.idle.shake + rig.shift
		)


## Shows brace step `step` of an HQ vehicle, below 0 the hull's own frame again (`BraceHull.show`).
func _show_brace(row: int, owner_id: int, step: int) -> void:
	BraceHull.show(self, row, owner_id, step)


## Shows the turret frame of row `row`'s turret angle, written only when the frame index changed.
func _show_turret(row: int, owner_id: int) -> void:
	var sheet: IsoSheetDef = _sheets[row]
	if sheet == null:
		return
	var aside: int = (_rigs[row] as Rig).idle.look  # An idle look: one frame off the aim.
	var dir: int = posmod(frame_of(_turret[row], sheet.counts[TURRET]) + aside, DIRECTIONS)
	if dir == _frames[row * 2 + 1]:  # The turret is the second part.
		return
	_frames[row * 2 + 1] = dir
	(_rigs[row] as Rig).touch()
	world_sort.show_frame(_layers[row * PARTS + TURRET], sheet, PART_NAMES[TURRET], dir, owner_id)


## Notes the kicks of one tick's SHOT records, once per tick (`ticked`, also each tick of a frame
## that plays several): a shooter with a turret that the local player may see, as `is_shown` says
## it, by the tile of its position in this tick's fog. A hidden enemy's shot kicks nothing, so
## nothing it does is drawn. The frame draws the kicks (`_kick_rigs`).
func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap == null:
		return
	_rig_life.note_shots(snap, true, _shot_check)
	_shots.note(snap)


## Whether a SHOT record kicks (`TurretSight.seen`); the callable `note_shots` asks.
func _shot_seen(snap: MatchSnapshot, at: int) -> bool:
	return _sight.seen(snap, at, runner, world_sort, reveal_enemies)


## Draws the kicks at match time (`LifeClock`, which a pause stops): the offsets of every kick that
## runs, written to the Turret and the Hull of its rig only when they changed. A kick whose rig is
## gone, or has no turret on the atlas, ends.
func _kick_rigs(snap: MatchSnapshot) -> void:
	_rig_life.follow(snap.match_serial)
	if _rig_life.count() == 0:
		return
	var live: int = _rig_life.advance(LifeClock.ms(snap, runner.alpha()))
	for slot: int in live:
		var row: int = snap.index_of(_rig_life.id_at(slot))
		if row < 0 or row >= _rigs.size() or _rigs[row] == null or _sheets[row] == null:
			_rig_life.end(slot)
		elif _layers[row * PARTS + TURRET] == null:
			_rig_life.end(slot)
		else:
			_apply_kick(row, _rig_life.turret_offset(slot), _rig_life.hull_offset(slot))
	_rig_life.sweep()


## Puts the Turret of row `row` at its mount plus `turret_offset` and its Hull at `hull_offset`,
## each only when it is not there already.
func _apply_kick(row: int, turret_offset: Vector2, hull_offset: Vector2) -> void:
	var rig: Rig = _rigs[row] as Rig
	var at: int = row * PARTS
	if hull_offset != rig.hull_kick or turret_offset != rig.turret_kick:
		rig.touch()
	if hull_offset != rig.hull_kick and _layers[at + HULL] != null:  # A sheet may lack the Hull.
		rig.hull_kick = hull_offset
		_layers[at + HULL].position = hull_offset + rig.idle.shake + rig.shift
		_rig_life.writes += 1
	if turret_offset != rig.turret_kick:
		rig.turret_kick = turret_offset
		var mount: Vector2 = _sheets[row].mount(_frames[row * 2]) * WorldSort.ART_SCALE
		_layers[at + TURRET].position = mount + turret_offset + rig.idle.shake + rig.shift
		_rig_life.writes += 1


## Writes what `RigLife.idle_step` changed for row `row`: the shake moves the Hull and the Turret
## off their rest (on top of the kicks), a look changes the Turret's region.
func _apply_idle(row: int, changed: int, owner_id: int) -> void:
	var rig: Rig = _rigs[row] as Rig
	rig.touch()
	if (changed & RigLife.CHANGED_SHAKE) != 0:
		_rig_life.writes += rig.shake(_sheets[row], _frames[row * 2])
	if (changed & RigLife.CHANGED_LOOK) != 0:
		_show_turret(row, owner_id)
		_rig_life.writes += 1
