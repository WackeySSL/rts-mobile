class_name DeployView
extends RefCounted
## The HQ vehicle's fold-out (ADR 0063 section 9, answer 4 A, plan P863). A function of the set-up's
## progress alone, read from the published snapshot (`ready_tick` against the type's
## `type_deploy_ticks`, on match time), so a resume and an enemy vehicle seen through the fog draw
## the same picture at the same instant. A row is "setting up" as `DeployOrder.is_setting_up` says
## (`deploy_cell` above 0 and `ready_tick` above 0: the snapshot has no `carry_mode`).
## Numbers: `LifeSettings.deploy_*`, never here.
## - The first `deploy_brace_percent` of the set-up: `UnitLayer` turns the vehicle (view only) to
##   `deploy_heading_degrees` and shows `deploy_brace_frames` brace frames in that heading
##   (`hull_step`). The collapse dust ring (`CollapseFx`, quiet: dust only) starts where it ends and
##   again each time it has lived out (`collapse_dust_ms`), so the rise stands behind dust.
## - From `deploy_hide_percent`: the vehicle is hidden under the dust (`hull_step` HIDDEN) and the
##   Headquarters' own body rises in `deploy_rise_steps` region trims (`rise_step`; ADR 0029's sink,
##   reversed: the foot stays on the ground, `BuildingCollapse._cut_body`'s whole texel rows, so no
##   seam), a `Deploy<id>` node of the `WorldSort` that `BuildingLayer` owns and plays. At the swap
##   it stands whole where the real building appears in the same frame, so nothing jumps; the
##   node is freed when the row is gone (swap, or the vehicle died). No alpha, no new material.
## - The vehicle's DIED with flag 6 draws nothing (`EffectsLayer`; a unit leaves no corpse).
## - `reduced`: no steps. At the hide the body shows whole and one dust puff is born.
## An enemy's rise shows only where its footprint is seen (or `reveal`), and its dust starts then.
## THE SEAM FOR THE BRACE ART (P864): the brace frames are fixtures until then, the hull's frame of
## the deploy heading for every step. `brace_part` and `brace_frame` name what `UnitLayer` shows:
## give the vehicle's sheet a `brace` part with `deploy_brace_frames` frames per direction (dressed
## like the hull) and both answer with it, nothing else changes.
## Allocates nothing per frame; nodes are made once per vehicle, in `_begin`.

const NONE: int = -1  ## `hull_step`: not setting up, the hull shows its heading as usual.
const HIDDEN: int = -2  ## `hull_step`: under the dust.
const BODY: StringName = &"hull"  ## The sheet part of a building's body (`BuildingLayer.BODY`).
const BRACE: StringName = &"brace"  ## The sheet part of the brace frames (P864).
const NO_FRAME: int = -1
const MAX_WAVES: int = 8  ## Rings of dust at most, for a set-up far longer than the data has.
const SALT_PUFF: int = 0x79000000  ## Of `LifeClock`: the look of the reduced puff.

var _sort: WorldSort
var _serial: int = -1
var _stamp: int = 0
var _list: Array[Rise] = []  ## The risen bodies that stand now, a few at most.


## One rising body: its node and what its trim was made from.
class Rise:
	var id: int = 0
	var stamp: int = 0
	var node: Node2D = null
	var body: Sprite2D = null
	var rect: Rect2 = Rect2()  ## The region and the offset of the whole picture.
	var base_y: float = 0.0
	var step: int = -1  ## The trim written; 0 is hidden.
	var tiles: Rect2i = Rect2i()
	var centre: Vector2 = Vector2.ZERO  ## The footprint centre, world px.
	var rise_px: float = 0.0
	var dusted: bool = false  ## The reduced puff is born.
	var waves: int = 0  ## The rings of dust started.
	var started: int = 0  ## The tick the set-up began.


func setup(sort: WorldSort) -> void:
	_sort = sort


## Whether the vehicle in `row` sets up: has its spot and a set-up end, and its type deploys.
static func setting_up(snap: MatchSnapshot, row: int) -> bool:
	return (
		snap.deploy_cell[row] > 0
		and snap.ready_tick[row] > 0
		and snap.type_deploys_to[snap.type_index[row]] >= 0
	)


## How far the set-up of `row` has come at match time `now_ms`, 0 to 1.
static func progress(snap: MatchSnapshot, row: int, now_ms: float) -> float:
	var total: int = snap.type_deploy_ticks[snap.type_index[row]]
	if total < 1:
		return 1.0
	var began: float = LifeClock.tick_ms(snap.ready_tick[row] - total)
	return clampf((now_ms - began) / LifeClock.tick_ms(total), 0.0, 1.0)


## What the vehicle's hull shows: `NONE` outside a set-up, `HIDDEN` from the hide, else the brace
## step, 0 to `deploy_brace_frames` - 1, one per equal share of the brace share of the set-up (the
## last frame holds until the hide).
static func hull_step(snap: MatchSnapshot, row: int, now_ms: float, life: LifeSettings) -> int:
	if not setting_up(snap, row):
		return NONE
	var done: float = progress(snap, row, now_ms)
	if done * 100.0 >= float(life.deploy_hide_percent):
		return HIDDEN
	var brace: float = maxf(float(life.deploy_brace_percent) / 100.0, 0.001)
	return clampi(
		floori(done / brace * float(life.deploy_brace_frames)),
		0,
		maxi(life.deploy_brace_frames - 1, 0)
	)


## How much of the Headquarters' picture stands: 0 before the hide, then 1 to `deploy_rise_steps`
## (at least 1), the last for the last share of the set-up so that it is whole at the swap. Whole
## from the hide under `reduced`.
static func rise_step(snap: MatchSnapshot, row: int, now_ms: float, life: LifeSettings) -> int:
	var steps: int = maxi(life.deploy_rise_steps, 1)
	var done: float = progress(snap, row, now_ms)
	var hide: float = float(life.deploy_hide_percent) / 100.0
	if done < hide:
		return 0
	if life.reduced:
		return steps
	var span: float = maxf(1.0 - hide, 0.001)
	return mini(floori((done - hide) / span * float(steps)) + 1, steps)


## The grid angle the vehicle turns to for its set-up (east is 0).
static func heading_rad(life: LifeSettings) -> float:
	return deg_to_rad(float(life.deploy_heading_degrees))


## The sheet part the brace frames are drawn from: the `brace` part once the art has one, else the
## hull (the fixture, the same frame for every step).
static func brace_part(sheet: IsoSheetDef) -> StringName:
	return BRACE if sheet.has_part(BRACE) else BODY


## The frame of `brace_part` for brace step `step`: the step itself for a `brace` part, 0 for the
## hull's one.
static func brace_frame(sheet: IsoSheetDef, step: int) -> int:
	return step if sheet.has_part(BRACE) else 0


## The risen bodies that stand now.
func count() -> int:
	return _list.size()


## The node of the risen body of vehicle `id`, null for none.
func node_of(id: int) -> Node2D:
	var rise: Rise = _find(id)
	return rise.node if rise != null else null


## The trim last written for vehicle `id` (0 hidden, up to `deploy_rise_steps`), -1 for none.
func step_of(id: int) -> int:
	var rise: Rise = _find(id)
	return rise.step if rise != null else -1


## Plays the rises of the setting-up vehicles of `snap` at match time `now_ms` for `player`
## (`reveal`: every enemy is seen), and frees the ones whose vehicle has left the rows. Dust is
## born through `air`, null for a scene with no `AirFx`.
func play(
	snap: MatchSnapshot, now_ms: float, player: int, reveal: bool, life: LifeSettings, air: AirFx
) -> void:
	if snap.match_serial != _serial:
		clear()
		_serial = snap.match_serial
	_stamp += 1
	var ready: PackedInt32Array = snap.ready_tick
	var from: float = float(life.deploy_hide_percent if life.reduced else life.deploy_brace_percent)
	for row: int in ready.size():
		if ready[row] <= 0 or not setting_up(snap, row):
			continue
		if progress(snap, row, now_ms) * 100.0 < from:
			continue
		var rise: Rise = _find(snap.unit_id[row])
		if rise == null:
			rise = _begin(snap, row)
		if rise != null:
			rise.stamp = _stamp
			_play_rise(rise, snap, row, now_ms, player, reveal, life, air)
	var at: int = _list.size() - 1
	while at >= 0:
		if _list[at].stamp != _stamp:
			_end(at)
		at -= 1


## Frees every rise (a new match).
func clear() -> void:
	while not _list.is_empty():
		_end(_list.size() - 1)


# One rise at this frame: its fog, its trim, its dust or puff.
func _play_rise(
	rise: Rise,
	snap: MatchSnapshot,
	row: int,
	now_ms: float,
	player: int,
	reveal: bool,
	life: LifeSettings,
	air: AirFx
) -> void:
	var seen: bool = (
		reveal
		or snap.owner[row] == player
		or BuildingLayer.footprint_seen(snap, player, rise.tiles)
	)
	var step: int = rise_step(snap, row, now_ms, life)
	if step != rise.step:
		rise.step = step
		_trim(rise, step, maxi(life.deploy_rise_steps, 1))
	var shown: bool = seen and step > 0
	if rise.node.visible != shown:
		rise.node.visible = shown
	if not seen or air == null:
		return
	var total: int = snap.type_deploy_ticks[snap.type_index[row]]
	if life.reduced:
		if step > 0 and not rise.dusted:  # One puff where the vehicle hides.
			rise.dusted = true
			var hide: int = rise.started + total * life.deploy_hide_percent / 100
			air.collapses().ring.add(
				CollapseFx.Style.DUST,
				rise.centre,
				LifeClock.tick_ms(hide),
				LifeClock.mix(rise.id, SALT_PUFF)
			)
		return
	# Rings of dust, the first where the bracing ends and one more each time the last has lived
	# out, until the set-up does: the rise stands behind dust all the way up.
	var first: int = rise.started + (total * life.deploy_brace_percent + 99) / 100
	var gap: int = (
		((life.collapse_dust_ms[1] - life.collapse_dust_ms[0]) * Sim.TICK_RATE + 999) / 1000
	)
	while rise.waves < MAX_WAVES:
		var from: int = first + rise.waves * maxi(gap, 1)
		if from >= rise.started + total or LifeClock.tick_ms(from) > now_ms:
			break
		rise.waves += 1
		var foot: int = snap.type_foot_w[snap.type_deploys_to[snap.type_index[row]]]
		air.collapses().start(rise.id, rise.centre, rise.rise_px, foot, from, true)


# Shows the lower `step` of `steps` shares of the picture's rows: the foot stays on the ground, the
# top comes up. Whole texel rows, as the sink's.
func _trim(rise: Rise, step: int, steps: int) -> void:
	var rows: float = rise.rect.size.y
	var cut: float = clampf(roundf(rows * float(steps - step) / float(steps)), 0.0, rows - 1.0)
	rise.body.region_rect = Rect2(rise.rect.position, Vector2(rise.rect.size.x, rows - cut))
	rise.body.offset.y = rise.base_y + cut


func _find(id: int) -> Rise:
	for rise: Rise in _list:
		if rise.id == id:
			return rise
	return null


# Makes the hidden node of the Headquarters' body at the footprint of row `row`; null where the art
# has no body for the owner's faction.
func _begin(snap: MatchSnapshot, row: int) -> Rise:
	var hq: int = snap.type_deploys_to[snap.type_index[row]]
	var sheet: IsoSheetDef = _sort.sheet(snap.type_ids[hq])
	if sheet == null or not sheet.has_part(BODY):
		return null
	var body: Sprite2D = Sprite2D.new()
	_sort.dress(body, sheet, BODY)
	_sort.show_frame(body, sheet, BODY, NO_FRAME, snap.owner[row])
	if not body.visible:
		body.free()
		return null
	var rise: Rise = Rise.new()
	rise.id = snap.unit_id[row]
	rise.body = body
	rise.rect = body.region_rect
	rise.base_y = body.offset.y
	var cell: int = snap.deploy_cell[row] - 1
	var foot: Vector2i = Vector2i(snap.type_foot_w[hq], snap.type_foot_h[hq])
	rise.tiles = Rect2i(cell % snap.map_cols, cell / snap.map_cols, foot.x, foot.y)
	var x: int = rise.tiles.position.x * World.MILLI_PER_TILE + foot.x * World.TILE_CENTRE
	var y: int = rise.tiles.position.y * World.MILLI_PER_TILE + foot.y * World.TILE_CENTRE
	var lift: int = _sort.relief.lift_at(x, y)
	rise.node = Node2D.new()
	rise.node.name = "Deploy%d" % rise.id
	rise.node.position = IsoProjection.ground_to_px(x, y) + Vector2(0.0, Relief.pad_px(lift))
	rise.node.visible = false
	body.position = Vector2(0.0, -float(Relief.sort_px(lift)))
	rise.node.add_child(body)
	rise.centre = rise.node.position + body.position
	rise.rise_px = maxf(
		float(foot.x * IsoProjection.HALF_H), -body.get_rect().position.y * body.scale.y
	)
	rise.started = snap.ready_tick[row] - snap.type_deploy_ticks[snap.type_index[row]]
	_sort.add_child(rise.node)
	_list.append(rise)
	return rise


func _end(at: int) -> void:
	var rise: Rise = _list[at]
	_list.remove_at(at)
	_sort.remove_child(rise.node)
	rise.node.queue_free()
