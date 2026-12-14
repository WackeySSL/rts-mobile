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
##   (`hull_step`). From where it ends to the swap, a row of `deploy_dust_puffs` dust puffs
##   (`CollapseFx`'s dust) is born every `deploy_dust_gap_ms` on the cut line, the footprint's
##   front corner, across `deploy_dust_spread_milli` of its width, so the seam stands in dust.
## - From `deploy_hide_percent`: the vehicle is hidden under the dust (`hull_step` HIDDEN) and the
##   Headquarters' own body rises in `deploy_rise_steps` region trims (`rise_step`; ADR 0029's sink,
##   reversed: the picture is moved down by the rows it hides, so its cut edge stays on the foot
##   line and the roof comes up first; `BuildingCollapse._cut_body`'s whole texel rows), a
##   `Deploy<id>` node of the `WorldSort` that `BuildingLayer` owns and plays. At the swap it stands
##   whole where the real building appears in the same frame, so nothing jumps; the
##   node is freed when the row is gone (swap, or the vehicle died). No alpha, no new material.
## - The vehicle's DIED with flag 6 draws nothing (`EffectsLayer`; a unit leaves no corpse).
## - `reduced`: no steps. At the hide the body shows whole and one dust puff is born.
## An enemy's rise shows only where its footprint is seen (or `reveal`), and its dust starts then.
## THE BRACE ART (P864): a sheet with a `brace` part (`deploy_brace_frames` frames, one direction,
## the deploy heading) shows it; one without keeps the hull's frame of the heading for every step.
## `brace_part`, `brace_dir` and `brace_frame` name what `UnitLayer` shows, `BraceHull` dresses the
## Hull for it.
## Allocates nothing per frame; nodes are made once per vehicle, in `_begin`. The rows with a
## `ready_tick` are listed once a tick, and a frame with none and no rise standing returns at once
## (plan P893a).

const NONE: int = -1  ## `hull_step`: not setting up, the hull shows its heading as usual.
const HIDDEN: int = -2  ## `hull_step`: under the dust.
const BODY: StringName = &"hull"  ## The sheet part of a building's body (`BuildingLayer.BODY`).
const BRACE: StringName = &"brace"  ## The sheet part of the brace frames (P864).
const NO_FRAME: int = -1
const MAX_WAVES: int = 64  ## Rows of dust at most, for a set-up far longer than the data has.
const SALT_ROW: int = 0x7A000000  ## Of `LifeClock`: the look of the rows' puffs.
const SALT_PUFF: int = 0x79000000  ## Of `LifeClock`: the look of the reduced puff.

## The vehicles whose Headquarters has no body frame for their faction, decided once in `_begin`:
## no rise, and the hull stays shown to the swap (`hull_step`). Static, so that `UnitLayer` reads
## what the scene's one DeployView decided; emptied with a new match.
static var _bare: Dictionary[int, bool] = {}

var _sort: WorldSort
var _serial: int = -1
var _stamp: int = 0
var _list: Array[Rise] = []  ## The risen bodies that stand now, a few at most.
## The rows whose `ready_tick` is above 0 at tick `_ready_tick` of `rows_version` `_ready_rows`,
## `_ready_count` of them; the list grows with the rows and is never made smaller.
var _ready: PackedInt32Array = PackedInt32Array()
var _ready_count: int = 0
var _ready_tick: int = -1
var _ready_rows: int = -1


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
	var dusted: bool = false  ## The reduced puff is born.
	var waves: int = 0  ## The rows of dust born.
	var foot_y: float = 0.0  ## The cut line (the footprint's front corner), world px.
	var half_w: float = 0.0  ## The footprint's half width, world px.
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
		if _bare.has(snap.unit_id[row]):  # No Headquarters to rise: the hull holds to the swap.
			return maxi(life.deploy_brace_frames - 1, 0)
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


## The direction (`d<NN>`) the brace frames are shown in: the one the `brace` part has (its deploy
## heading, `IsoSheetDef.brace_dir`), else `hull_dir`, the hull's frame of the heading.
static func brace_dir(sheet: IsoSheetDef, hull_dir: int) -> int:
	return sheet.brace_dir if sheet.has_part(BRACE) else hull_dir


## The risen bodies that stand now.
func count() -> int:
	return _list.size()


## The node of the risen body of vehicle `id`, null for none.
func node_of(id: int) -> Node2D:
	var rise: Rise = _find(id)
	return rise.node if rise != null else null


## The rows of dust born for vehicle `id`, -1 for none.
func waves_of(id: int) -> int:
	var rise: Rise = _find(id)
	return rise.waves if rise != null else -1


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
	if snap.tick != _ready_tick or snap.rows_version != _ready_rows:
		_list_ready(snap)
	if _ready_count == 0 and _list.is_empty():
		return  # No set-up and no rise: nothing to play or free.
	_stamp += 1
	var from: float = float(life.deploy_hide_percent if life.reduced else life.deploy_brace_percent)
	for index: int in _ready_count:
		var row: int = _ready[index]
		if not setting_up(snap, row):
			continue
		if progress(snap, row, now_ms) * 100.0 < from:
			continue
		var rise: Rise = _find(snap.unit_id[row])
		if rise == null and not _bare.has(snap.unit_id[row]):
			rise = _begin(snap, row)
		if rise != null:
			rise.stamp = _stamp
			_play_rise(rise, snap, row, now_ms, player, reveal, life, air)
	var at: int = _list.size() - 1
	while at >= 0:
		if _list[at].stamp != _stamp:
			_end(at)
		at -= 1


## Lists the rows of `snap` whose `ready_tick` is above 0, in row order, for its tick.
func _list_ready(snap: MatchSnapshot) -> void:
	_ready_tick = snap.tick
	_ready_rows = snap.rows_version
	_ready_count = 0
	var ready: PackedInt32Array = snap.ready_tick
	if _ready.size() < ready.size():
		_ready.resize(ready.size())
	for row: int in ready.size():
		if ready[row] > 0:
			_ready[_ready_count] = row
			_ready_count += 1


## Frees every rise (a new match).
func clear() -> void:
	_ready_tick = -1
	while not _list.is_empty():
		_end(_list.size() - 1)
	_bare.clear()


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
	# Rows of dust on the cut line, the first where the bracing ends and one every
	# `deploy_dust_gap_ms` until the set-up does: the seam stands in dust all the way up.
	var first_ms: float = LifeClock.tick_ms(
		rise.started + (total * life.deploy_brace_percent + 99) / 100
	)
	var end_ms: float = LifeClock.tick_ms(rise.started + total)
	var gap: float = float(maxi(life.deploy_dust_gap_ms, 1))
	var puffs: int = maxi(life.deploy_dust_puffs, 1)
	var spread: float = rise.half_w * float(life.deploy_dust_spread_milli) / 1000.0
	var ring: FxRing = air.collapses().ring
	var lived: float = float(life.collapse_dust_life_ms)
	while rise.waves < MAX_WAVES:
		var born: float = first_ms + float(rise.waves) * gap
		if born >= end_ms or born > now_ms:
			break
		rise.waves += 1
		# A row that has lived out (a resume, an enemy first seen late) is only counted, and a row
		# the ring has no free room for is skipped: no live puff of another sequence is overwritten.
		if born + lived <= now_ms or ring.count() + puffs > ring.capacity():
			continue
		for k: int in puffs:
			var share: float = (2.0 * float(k) / float(puffs - 1) - 1.0) if puffs > 1 else 0.0
			var spot: Vector2 = Vector2(rise.centre.x + share * spread, rise.foot_y)
			var look: int = LifeClock.mix(rise.id, SALT_ROW + (rise.waves - 1) * puffs + k)
			ring.add(CollapseFx.Style.DUST, spot, born, look)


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
		_bare[snap.unit_id[row]] = true
		return null
	var body: Sprite2D = Sprite2D.new()
	_sort.dress(body, sheet, BODY)
	_sort.show_frame(body, sheet, BODY, NO_FRAME, snap.owner[row])
	if not body.visible:  # Decided once: no Sprite2D is made for it again.
		body.free()
		_bare[snap.unit_id[row]] = true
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
	rise.foot_y = rise.centre.y + float((foot.x + foot.y) * IsoProjection.HALF_H) * 0.5
	rise.half_w = float((foot.x + foot.y) * IsoProjection.HALF_W) * 0.5
	rise.started = snap.ready_tick[row] - snap.type_deploy_ticks[snap.type_index[row]]
	_sort.add_child(rise.node)
	_list.append(rise)
	return rise


func _end(at: int) -> void:
	var rise: Rise = _list[at]
	_list.remove_at(at)
	_sort.remove_child(rise.node)
	rise.node.queue_free()
