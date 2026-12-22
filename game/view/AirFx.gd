class_name AirFx
extends Node2D
## The smoke, steam and flames that rise from buildings (ADR 0027 sections 3, 4 and 9, plan P145),
## at absolute z 25 (over every sorted sprite, under the bars and the projectiles). A ring of
## `life.emitter_slots` slots in packed arrays, drawn in one `_draw` from the effects page
## (FxPage); it costs no object per puff and allocates nothing per frame. Its quota is its own: no
## other effect takes a slot of it and it takes none of theirs.
## A puff is born in `ticked` at an emitter of the sheet of a building (`smoke`, `steam` and `flame`
## points; a vehicle's `exhaust` is `PuffFx`'s and `launch` `StrikeFx`'s) when the building is
## complete (no site), online (not blacked out) and shown to the local player
## (`BuildingLayer.is_shown`: an own one always, an enemy one only while its footprint is seen), and
## its spot is in the view rect grown by a tile. An emitter puffs every `emit_ms` of its sprite
## kind (never faster than `MIN_EMIT_MS`, so it has at most four puffs alive) from a phase of its
## own, `LifeClock.pick` of the building's id and the emitter's index, so two Turbine Halls, and
## the two stacks of one, do not puff in step. The cycle is a function of the tick alone, so a run
## is the same on every device. The ring overwrites its oldest puff when full.
## A puff lives `emit_life_ms` of its kind (at most `MAX_LIFE_MS`) of match time (`LifeClock`): it
## rises `emit_rise_px` and drifts `emit_drift_px` east while smoke and steam grow from
## `emit_grow_from` to `emit_grow_to` times their frame. A flame keeps its base on its point (no
## rise, no drift) and changes size from `emit_flame_from` to `emit_flame_to`; with a birth every
## 500 ms and a life of 700 the flames overlap into one steady fire that changes frame at each
## birth. Smoke and steam fade from `emit_alpha` to 0 over their life; a flame holds `emit_alpha`
## and fades only over the overlap at the end of its life (the life beyond the time between
## births), so the fire does not pulse. Which frame a puff shows, and whether a flame is
## mirrored (the only kind that may be, `LifeRegions.mirrorable`), is `LifeClock.mix` of the id and
## the tick.
## The flames (the stack flare here, the damage, collapse and jet flames of the rings) are the
## shader's (P771): their quads are painted into the FxUber child with `fx_uber.gdshader`'s FLAME
## mode, the glow with GLOW; `life.reduced` has no material and draws them as the sprites, in this
## item, exactly as before the shader.
## A refinery pumps while a tanker is docked at its bay (`DockView.bay_busy`, plan P804): its
## emitters puff at `life.pump_emit_ms` and each such puff is `life.pump_scale` times its size, so
## the Oil Works' flare burns bigger and the Salt Hall's pans steam more; the anchors stay the
## emitters' (ADR 0059 answer 6: a puff's base on its roof point).
## The ambient is dropped by `life.reduced`: nothing is born and the ring is emptied on the switch;
## a new match empties it too. An ambient emitter stops from the stage its sheet's `emitter_quiet`
## names (an empty one reads as all zeros: it never stops), when the building is that damaged.
## The hit ring (`HitFx`, ADR 0029 section 7: the flash and chips where a shot hits a shown
## building) is a third ring, planned and drawn with the others, and so is the collapse ring
## (`CollapseFx`, section 8: the flash, fire, dust and debris of a building that falls), and a
## fourth holds the small puffs (`PuffFx`, plans P149 and P150: the muzzle smoke of a shot and the
## exhaust of a vehicle, which `reduced` takes out of it, and the sparks of a construction site,
## which it keeps).
## The repair effects (`RepairFx`, plan P281: weld sparks, a medic's glow, the Drone Dock's drone,
## from the `REPAIRED` records of seen units) have two rings of their own, planned and drawn
## with the others, and a drone pool drawn at the end of `_draw`.
## The damage ring (`DamageFx`, `FxRing`, ADR 0029 section 6) is a second ring of its own, planned
## and drawn in the same `_draw` from the same texture; every glow of it is drawn before every
## other quad, and a switch to `reduced` leaves its puffs alive.

const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")
const Z: int = 25
## The emitter kinds of a sheet this layer draws, in the order of the per-kind arrays.
const EMITTERS: Array[StringName] = [&"smoke", &"steam", &"flame"]
const FLAME: int = 2
## The emitter sprites drawn as a baked flipbook instead (P764): sprite -> strip of the page. The
## stack smoke plays the `smoke` strip once over its life, its base anchor on the roof emitter.
const FLIPBOOK_OF: Dictionary[StringName, StringName] = {&"smoke": &"smoke"}
## Salt of `LifeClock.pick` for the phase of an emitter and of `mix` for a puff's look: far from
## RigLife's (0x1... to 0x3...), the dust's (0x4...) and the building animations' (0x5...).
const SALT_EMIT: int = 0x60000000
const SALT_LOOK: int = 0x68000000
## An emitter puffs no faster than this and a puff lives no longer than this (ADR 0027 section 3:
## at most four alive from one emitter).
## The latest fraction of a tick the rings are planned at. A tick that is not published yet is never
## shown, since `MatchRunner.alpha()` holds 1.0 while a worker tick is awaited and the glow of a
## flame ends on the next tick. Keep it below `1 - 1 ms / tick_ms(1)` (the glow's 1 ms fade, about
## 0.985).
const MAX_PLAN_ALPHA: float = 0.98
const MIN_EMIT_MS: int = 500
const MAX_LIFE_MS: int = 2000

@export var runner: MatchRunner
@export var camera: RtsCamera
@export var life: LifeSettings
## Shows the shots of tiles the fog hides too (`PuffFx`); who else is shown follows
## `building_layer.is_shown` and `unit_layer.is_shown` (which have their own `reveal_enemies`).
@export var reveal_enemies: bool = false
## Says whether a building is shown to the local player, and where its sheet is.
@export var building_layer: BuildingLayer
## Says which units are shown and where their rigs are drawn (the damaged vehicles' smoke).
@export var unit_layer: UnitLayer
## Which refineries have a tanker at their bay (P804); null reads `unit_layer.docks`, which the unit
## layer begins every frame. A test sets its own.
var docks: DockView = null

var _page: FxPage = FxPage.shared()  ## The effects page: the one texture of this layer.
var _regions: Array[Rect2] = []  ## The frames of every kind, kind after kind.
var _first_region: PackedInt32Array = PackedInt32Array()  ## Per kind: first frame in `_regions`.
var _frames: PackedInt32Array = PackedInt32Array()
var _anchors: PackedVector2Array = PackedVector2Array()
var _mirror: PackedByteArray = PackedByteArray()  ## Per kind: 1 when it may be drawn mirrored.
var _emit_ms: PackedInt32Array = PackedInt32Array()  ## Per kind, from `life` at the last tick.
var _pump_ms: PackedInt32Array = PackedInt32Array()  ## Per kind, the rate while pumping (P804).
var _pump_scale: PackedFloat32Array = PackedFloat32Array()  ## Per kind, the size while pumping.
var _life_ms: PackedInt32Array = PackedInt32Array()
var _serial: int = -1  ## match_serial the ring belongs to.
var _types_serial: int = -1  ## match_serial the emitter table was made for.
## The emitters of each building type, flat: type t has `_type_first[t]` to `_type_first[t + 1]`.
var _type_first: PackedInt32Array = PackedInt32Array()
var _em_kind: PackedByteArray = PackedByteArray()
var _em_index: PackedByteArray = PackedByteArray()  ## The emitter's index in its sheet.
var _em_at: PackedVector2Array = PackedVector2Array()  ## World px from the footprint centre.
## The stage (1 or 2) from which the emitter goes quiet, 0 for never.
var _em_quiet: PackedByteArray = PackedByteArray()
var _type_pumps: PackedByteArray = PackedByteArray()  ## Per type: 1 when its sheet has a bay.
var _rows: FxRows = FxRows.new()  ## The rows each effect may play on (row 274).
var _life_read: LifeSettings = null  ## The settings whose numbers the effects have (`_read_life`).
var _reads: int = 0  ## How often they were taken: once in a match.
var _dmg: DamageFx = DamageFx.new()
## The other rings, planned and drawn with the ambient one: a ring is added with one line here.
var _hit: HitFx = HitFx.new()
var _collapse: CollapseFx = CollapseFx.new()
var _puff: PuffFx = PuffFx.new()
var _repair: RepairFx = RepairFx.new()
var _rings: Array[FxRing] = [
	_dmg.ring, _hit.ring, _collapse.ring, _puff.ring, _repair.weld, _repair.heal
]
var _ring_quads: int = 0  ## Quads of the rings' plans.
var _size: int = 0  ## Slots in the ring (`life.emitter_slots` when it was made).
var _head: int = 0
var _count: int = 0
var _born: PackedInt32Array = PackedInt32Array()
var _at: PackedVector2Array = PackedVector2Array()  ## World px of the puff's birth.
var _kind: PackedByteArray = PackedByteArray()
var _seed: PackedInt32Array = PackedInt32Array()  ## The look each puff was given (shader seed).
var _frame: PackedByteArray = PackedByteArray()
var _flip: PackedByteArray = PackedByteArray()
var _scale: PackedFloat32Array = PackedFloat32Array()  ## Per puff: 1, or the pumping size.
## The frame's plan, one quad per live puff: its bounding rect at 4i, kind, frame, flip and alpha.
var _quad_rect: PackedFloat32Array = PackedFloat32Array()
var _quad_kind: PackedByteArray = PackedByteArray()
var _quad_frame: PackedByteArray = PackedByteArray()
var _quad_flip: PackedByteArray = PackedByteArray()
var _quad_alpha: PackedFloat32Array = PackedFloat32Array()
var _quad_age: PackedFloat32Array = PackedFloat32Array()  ## How far through its life (the shader).
var _quad_seed: PackedInt32Array = PackedInt32Array()
var _strips: Array[StringName] = []  ## Per kind: the flipbook strip it plays, &"" for a sprite.
var _old_px: PackedFloat32Array = PackedFloat32Array()  ## Per kind: its sprite's width.
## Per kind: the constant scale of a flipbook kind (`FxRegions.late_scale`), read with the numbers.
var _late: PackedFloat32Array = PackedFloat32Array()
var _quads: int = 0
var _drawn_quads: int = 0  ## Quads the last `_draw` painted in this item.
var _drawn_coded: int = 0  ## Ambient flames the last `_paint_coded` painted in the FxUber item.
var _fx: FxUber = null  ## The uber material's item (ADR 0059): the flames and glow are drawn in it.


func _init() -> void:
	z_index = Z
	z_as_relative = false
	_dmg.rows = _rows
	_puff.rows = _rows


func _ready() -> void:
	if life == null:
		life = DEFAULT_LIFE
	for kind: StringName in EMITTERS:  # The only place the kinds' names are used.
		var sprite: StringName = LifeRegions.EMITTER_SPRITE[kind]
		_first_region.append(_regions.size())
		_old_px.append(_page.life_region(sprite, 0).size.x)
		var strip: StringName = FLIPBOOK_OF.get(sprite, &"")
		if strip != &"" and _page.frame_region(strip, 0).size != Vector2.ZERO:
			_strips.append(strip)  # One look of FRAMES cells, never mirrored (the light is baked).
			_frames.append(1)
			_anchors.append(FxRegions.anchor(strip))
			_mirror.append(0)
			for frame: int in FxRegions.FRAMES:
				_regions.append(_page.frame_region(strip, frame))
			continue
		_strips.append(&"")
		_frames.append(LifeRegions.FRAMES[sprite])
		_anchors.append(LifeRegions.ANCHOR[sprite])
		_mirror.append(1 if LifeRegions.mirrorable(sprite) else 0)
		for frame: int in LifeRegions.FRAMES[sprite]:
			_regions.append(_page.life_region(sprite, frame))
	_fx = FxUber.attach(self)
	_fx.painter = _paint_coded
	_emit_ms.resize(EMITTERS.size())
	_pump_ms.resize(EMITTERS.size())
	_pump_scale.resize(EMITTERS.size())
	_life_ms.resize(EMITTERS.size())
	_late.resize(EMITTERS.size())
	if building_layer != null:  # The layer starts the collapse puffs and the crater smoke here.
		building_layer.collapse().air = self
	if runner != null:
		runner.ticked.connect(_on_ticked)


func _process(_delta: float) -> void:
	var had_plan: bool = _quads > 0 or _ring_quads > 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	_follow_match(snap)
	_puff.follow_reduced(life.reduced)
	_repair.follow_reduced(life.reduced)
	if life.reduced:
		if _count > 0 or _quads > 0:  # The switch to reduced: nothing stays frozen mid-life.
			_empty()
			had_plan = true
	else:
		_make_ring_if_resized()
		_plan(snap)
	_ring_quads = 0
	var now_ms: float = LifeClock.ms(snap, minf(runner.alpha(), MAX_PLAN_ALPHA))
	_fx.follow(now_ms, life.reduced, life)
	for ring: FxRing in _rings:
		ring.use_sprites = life.reduced
		ring.plan(now_ms)
		_ring_quads += ring.quad_count()
	_repair.plan(now_ms, snap, life, FogLayer.local_player_of(runner), reveal_enemies)
	_ring_quads += _repair.quad_count()
	if had_plan or _quads > 0 or _ring_quads > 0:
		queue_redraw()
		_fx.queue_redraw()


func _draw() -> void:
	_drawn_quads = 0
	var page: Texture2D = _page.texture()
	for ring: FxRing in _rings:  # The glow pass, under every other quad.
		ring.draw(self, page, FxRing.GLOW)
	var mirrored: bool = false
	for index: int in _quads:
		if _quad_kind[index] == FLAME and not life.reduced:
			continue  # The shader's (`_paint_coded`).
		_drawn_quads += 1
		var rect: Rect2 = quad_rect(index)
		var color: Color = Color(1.0, 1.0, 1.0, _quad_alpha[index])
		var region: Rect2 = _regions[_first_region[_quad_kind[index]] + _quad_frame[index]]
		if _quad_flip[index] == 1:
			# Mirrored about the vertical edge of its box: the box's right edge is the origin.
			draw_set_transform(Vector2(rect.end.x, rect.position.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect_region(page, Rect2(Vector2.ZERO, rect.size), region, color)
			mirrored = true
		else:
			if mirrored:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				mirrored = false
			draw_texture_rect_region(page, rect, region, color)
	if mirrored:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for pass_of: int in range(FxRing.CLOUD, FxRing.PASSES):  # Clouds, then the flames over them.
		for ring: FxRing in _rings:
			ring.draw(self, page, pass_of)
	_repair.draw(self, page)  # The drones, over everything else of the item.


## Paints the shader's quads into the FxUber item: the ambient flames, then the rings' glow, flames
## and jets. Allocates nothing.
func _paint_coded(item: CanvasItem) -> void:
	_drawn_coded = 0
	if life.reduced:
		return
	var page: Texture2D = _page.texture()
	var uv: Rect2 = _page.uv_region()
	for index: int in _quads:
		if _quad_kind[index] == FLAME:
			_drawn_coded += 1
			var code: Color = FxShade.encode(
				FxShade.Mode.FLAME, _quad_age[index], _quad_seed[index] & 255, _quad_alpha[index]
			)
			item.draw_texture_rect_region(page, coded_rect(index), uv, code)
	for ring: FxRing in _rings:
		ring.draw_coded(item, page)


## The damage particles (a test hook); their ring is the first of `_rings`.
func damage() -> DamageFx:
	return _dmg


## Starts a crater source: smoke and embers over the spot of a building of type index `type` that
## fell (ADR 0029 section 6; P165's collapse calls it when it ends). `centre` is the footprint
## centre in world px, `foot` the footprint in tiles, `owner_id` its player, `tick` the tick the
## smoke starts in. The damage points at ground height come from the type's sheet (`DamageFx`).
## Named apart from `DecalLayer.add_crater`, which lays the crater itself.
func add_crater_source(
	id: int, centre: Vector2, type: int, foot: Rect2i, owner_id: int, tick: int
) -> void:
	_dmg.add_crater(life, id, centre, type, foot, owner_id, tick)


## Ends the crater sources over `foot` (tiles): a building was placed there. Their puffs live out.
func end_crater_sources_on(foot: Rect2i) -> void:
	_dmg.end_craters_on(foot)


## The collapse particles (`BuildingCollapse` starts them); their ring is the third of `_rings`.
func collapses() -> CollapseFx:
	return _collapse


## The hit feedback (a test hook); its ring is the second of `_rings`.
func hits() -> HitFx:
	return _hit


## The muzzle smoke, exhaust and construction sparks (a test hook); its ring is the fourth of
## `_rings`.
func puffs() -> PuffFx:
	return _puff


## The repair effects (`RepairFx`, P281: a test hook); its rings are the last two of `_rings`.
func repairs() -> RepairFx:
	return _repair


## Puffs in the ring, alive or not yet overwritten.
func slot_count() -> int:
	return _count


## Quads of the last frame's plan (the puffs alive), at most `life.emitter_slots`.
func quad_count() -> int:
	return _quads


## Quads the last frame painted: the sprites of `_draw` and the shader's flames of `_paint_coded`,
## so a plan painted one for one gives `quad_count()`.
func drawn_quads() -> int:
	return _drawn_quads + _drawn_coded


## Quad `index` of the plan: the box it is drawn in (world px), its kind (an index of `EMITTERS`),
## its frame, whether it is mirrored in x, and its alpha.
func quad_rect(index: int) -> Rect2:
	var at: int = index * 4
	return Rect2(_quad_rect[at], _quad_rect[at + 1], _quad_rect[at + 2], _quad_rect[at + 3])


func quad_kind(index: int) -> int:
	return _quad_kind[index]


## The box a flame quad is painted in by the shader: the plan's box cut at the sprite's anchor,
## so the flame's base is on the emitter's point (the bottom edge's middle). Other quads: their box.
func coded_rect(index: int) -> Rect2:
	var rect: Rect2 = quad_rect(index)
	var kind: int = _quad_kind[index]
	if kind == FLAME:
		rect.size.y *= _anchors[kind].y / _regions[_first_region[kind]].size.y
	return rect


func quad_frame(index: int) -> int:
	return _quad_frame[index]


## The page region quad `index` is drawn from.
func quad_region(index: int) -> Rect2:
	return _regions[_first_region[_quad_kind[index]] + _quad_frame[index]]


func quad_flipped(index: int) -> bool:
	return _quad_flip[index] == 1


func quad_alpha(index: int) -> float:
	return _quad_alpha[index]


## Where the puff in slot `slot` was born (world px) and the tick it was born in.
func puff_at(slot: int) -> Vector2:
	return _at[slot]


func puff_born(slot: int) -> int:
	return _born[slot]


## The texture a `_draw` paints from: the only one of this layer.
func texture() -> Texture2D:
	return _page.texture()


## The tick at which an emitter of `every` ms from `phase` ms puffs: the cycle number of the match
## time `tick`, integers only (a tick lasts 1000 / TICK_RATE ms).
@warning_ignore("integer_division")
static func cycle(tick: int, phase: int, every: int) -> int:
	return (tick * 1000 + phase * Sim.TICK_RATE) / (every * Sim.TICK_RATE)


## The ms an emitter of `every` ms waits before its first puff: `LifeClock.pick` of the building's
## id and the emitter's index.
static func phase_ms(id: int, index: int, every: int) -> int:
	return LifeClock.pick(id, SALT_EMIT + index, every)


func _follow_match(snap: MatchSnapshot) -> void:
	if snap.match_serial != _serial:
		_serial = snap.match_serial
		_empty()
		for ring: FxRing in _rings:
			ring.clear()
		_dmg.end_craters()
		_collapse.end_all()
		_puff.forget()
		_repair.forget()


func _empty() -> void:
	_head = 0
	_count = 0
	_quads = 0


func _make_ring_if_resized() -> void:
	var want: int = maxi(life.emitter_slots, 0)
	if want == _size:
		return
	_size = want
	_born.resize(_size)
	_at.resize(_size)
	_kind.resize(_size)
	_seed.resize(_size)
	_frame.resize(_size)
	_flip.resize(_size)
	_scale.resize(_size)
	_quad_rect.resize(_size * 4)
	_quad_kind.resize(_size)
	_quad_frame.resize(_size)
	_quad_flip.resize(_size)
	_quad_alpha.resize(_size)
	_quad_age.resize(_size)
	_quad_seed.resize(_size)
	_empty()


## Gives every effect the numbers of `life`: when the layer gets its settings and at each new match,
## not every tick. The game changes only `reduced`, which is read where it is used; a test that
## changes another number in a running match sets `_life_read` to null after it.
func _read_life() -> void:
	if _life_read == life:
		return
	_life_read = life
	_reads += 1
	_read_numbers()
	_dmg.read(life)
	_hit.read(life)
	_puff.read(life)
	_repair.read(life)
	_collapse.read(life)


## Reads the rate and the life of each kind from `life`, held to the rules of ADR 0027 section 3.
func _read_numbers() -> void:
	for kind: int in EMITTERS.size():
		var sprite: StringName = LifeRegions.EMITTER_SPRITE[EMITTERS[kind]]
		var every: int = life.emit_ms.get(sprite, 0)
		_emit_ms[kind] = maxi(every, MIN_EMIT_MS) if every > 0 else 0
		var pumped: int = life.pump_emit_ms.get(sprite, every)
		_pump_ms[kind] = maxi(pumped, MIN_EMIT_MS) if pumped > 0 and every > 0 else _emit_ms[kind]
		_pump_scale[kind] = maxf(life.pump_scale.get(sprite, 1.0), 0.0)
		_life_ms[kind] = clampi(life.emit_life_ms.get(sprite, 0), 0, MAX_LIFE_MS)
		if _strips[kind] != &"":  # A flipbook swells by itself: one scale, the same for every puff.
			var grown: Vector2 = Vector2(life.emit_grow_from, life.emit_grow_to)
			_late[kind] = FxRegions.late_scale(_strips[kind], _old_px[kind], grown)


## Makes the table of the emitters of each building type, once a match: the sheet's `smoke`,
## `steam` and `flame` points, at the art scale, and the damage points (`DamageFx.build`). False
## while the layer has no sheets yet.
func _sync_types(snap: MatchSnapshot) -> bool:
	if _types_serial == snap.match_serial:
		return true
	var sort: WorldSort = building_layer.world_sort
	if sort == null:
		return false
	sort.sync()  # The sheets of this match's baked atlas, whichever layer ticked first.
	_types_serial = snap.match_serial
	_type_first.clear()
	_em_kind.clear()
	_em_index.clear()
	_em_at.clear()
	_em_quiet.clear()
	_type_pumps.resize(snap.type_ids.size())
	_type_pumps.fill(0)
	for type: int in snap.type_ids.size():
		_type_first.append(_em_kind.size())
		var sheet: IsoSheetDef = sort.sheet(snap.type_ids[type])
		if sheet == null or not WorldSort.is_building(snap, type):
			continue
		_type_pumps[type] = 1 if sheet.emitters.has(DockView.BAY_KIND) else 0
		for index: int in sheet.emitters.size():
			var kind: int = _emitter_kind(sheet.emitters[index])
			if kind >= 0:
				_em_kind.append(kind)
				_em_index.append(index)
				_em_at.append(sheet.emitter_point(index, -1) * WorldSort.ART_SCALE)
				_em_quiet.append(
					sheet.emitter_quiet[index] if index < sheet.emitter_quiet.size() else 0
				)
	_type_first.append(_em_kind.size())
	_dmg.build(snap, sort)
	_puff.build(snap, sort)
	var uses: PackedByteArray = PackedByteArray()
	uses.resize(snap.type_ids.size())
	for type: int in uses.size():
		uses[type] = (
			(FxRows.AMBIENT if _type_first[type + 1] > _type_first[type] else 0)
			| (FxRows.DAMAGE if _dmg.can_burn(type) else 0)
			| (FxRows.EXHAUST if _puff.has_exhaust(type) else 0)
			| (FxRows.BUILDING if WorldSort.is_building(snap, type) else 0)
		)
	_rows.set_types(uses)
	_life_read = null
	return true


## The index in `EMITTERS` of the sheet's emitter name, -1 for one this layer does not draw.
func _emitter_kind(named: String) -> int:
	for kind: int in EMITTERS.size():
		if String(EMITTERS[kind]) == named:
			return kind
	return -1


## One tick: a puff at each ambient emitter whose cycle turned over (`_emit_ambient`) and the
## damage particles of the damaged buildings and vehicles in view (`DamageFx`).
func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap == null or life == null:
		return
	_follow_match(snap)
	if building_layer == null:
		return
	# The buildings that fell or were placed in this tick first: the layer starts the collapses and
	# ends the crater smoke under a new building before the rings below are fed.
	building_layer.sync_rows()
	_make_ring_if_resized()
	if not _sync_types(snap):
		return
	_rows.sync(snap)
	_read_life()
	var local: int = FogLayer.local_player_of(runner)
	var to_local: Transform2D = get_global_transform().affine_inverse()
	var view: Rect2 = Rect2()  # Without a camera nothing is in view.
	if camera != null:
		view = camera.visible_world_rect().grow(BuildingLayer.ANIM_MARGIN_PX)
	if _size > 0 and not life.reduced:
		_emit_ambient(snap, view)
	_dmg.emit(snap, view, life, building_layer, unit_layer, to_local, local)
	_hit.emit(snap, life, building_layer, view)
	_puff.emit(snap, life, view, building_layer, unit_layer, to_local, local, reveal_enemies)
	_repair.emit(snap, life, view, local, reveal_enemies)
	_collapse.emit(snap, life, view)


## A puff at each ambient emitter whose cycle turned over, of a building the player can see that is
## complete and online, and not so damaged that its sheet has the emitter go quiet.
func _emit_ambient(snap: MatchSnapshot, view: Rect2) -> void:
	var tick: int = snap.tick
	var types: PackedInt32Array = snap.type_index
	var building: PackedInt32Array = snap.build_left
	var offline: PackedInt32Array = snap.offline_until
	var ids: PackedInt32Array = snap.unit_id
	var bays: DockView = docks if docks != null else (unit_layer.docks if unit_layer else null)
	for row: int in _rows.walk(_rows.ambient):
		if building[row] != 0 or offline[row] > tick:
			continue
		var first: int = _type_first[types[row]]
		var last: int = _type_first[types[row] + 1]
		if not building_layer.is_shown(row):
			continue
		# A refinery with a tanker at its bay pumps (P804): its own rate and size.
		var pumping: bool = (
			bays != null and _type_pumps[types[row]] == 1 and bays.bay_busy(ids[row])
		)
		var centre: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		var stage: int = -1  # Read when an emitter of the row can go quiet.
		for em: int in range(first, last):
			var kind: int = _em_kind[em]
			var every: int = _pump_ms[kind] if pumping else _emit_ms[kind]
			if every <= 0:
				continue
			if _em_quiet[em] > 0:
				if stage < 0:
					stage = _stage_of(snap, row)
				if stage >= _em_quiet[em]:
					continue
			var phase: int = phase_ms(ids[row], _em_index[em], every)
			if not LifeClock.turned(tick, phase, every):
				continue
			var spot: Vector2 = centre + _em_at[em]
			if view.has_point(spot):
				var look: int = LifeClock.mix(ids[row], SALT_LOOK + tick + em)
				_add(spot, tick, kind, look, _pump_scale[kind] if pumping else 1.0)


## The damage stage of building row `row` (`BuildingDamage.stage_of` with the building lines).
func _stage_of(snap: MatchSnapshot, row: int) -> int:
	var max_hp: int = snap.type_max_hp[snap.type_index[row]]
	return BuildingDamage.stage_of(snap.hp[row], max_hp, life.building_stage_percent)


## The newest puff takes the next slot, which holds the oldest once the ring is full. `look` picks
## the frame and the mirroring, `scale` the size (1, or a pumping refinery's, P804).
func _add(spot: Vector2, tick: int, kind: int, look: int, scale: float = 1.0) -> void:
	_born[_head] = tick
	_at[_head] = spot
	_kind[_head] = kind
	_seed[_head] = look & LifeClock.MASK31
	_frame[_head] = look % _frames[kind]
	_flip[_head] = (look >> 16) & _mirror[kind]
	_scale[_head] = scale
	_head = (_head + 1) % _size
	_count = mini(_count + 1, _size)


## The quads of the puffs that are alive at the frame's match time. Allocates nothing.
func _plan(snap: MatchSnapshot) -> void:
	_quads = 0
	if _count == 0:
		return
	var now_ms: float = LifeClock.ms(snap, runner.alpha())
	var rise: float = life.emit_rise_px
	var drift: float = life.emit_drift_px
	var grow_from: float = life.emit_grow_from
	var grow_to: float = life.emit_grow_to
	var flame_from: float = life.emit_flame_from
	var flame_to: float = life.emit_flame_to
	var alpha: float = life.emit_alpha
	var oldest: int = _head - _count + _size  # Oldest first, so a newer puff lands over an older.
	for step: int in _count:
		var slot: int = (oldest + step) % _size
		var kind: int = _kind[slot]
		var span: float = float(_life_ms[kind])
		var age: float = LifeClock.age_ms(now_ms, LifeClock.tick_ms(_born[slot]))
		if age >= span:
			continue
		var t: float = age / span
		var grow: float = (
			lerpf(flame_from, flame_to, t) if kind == FLAME else lerpf(grow_from, grow_to, t)
		)
		var frame: int = _frame[slot]
		if _strips[kind] != &"":  # A flipbook: a cell by age, a constant scale, no growth.
			grow = _late[kind]
			frame = FxRegions.once_frame(t)
		grow *= _scale[slot]
		var anchor: Vector2 = _anchors[kind]
		var size: Vector2 = _regions[_first_region[kind] + frame].size * grow
		var moved: float = 0.0 if kind == FLAME else t  # A flame stays on its stack.
		var at: Vector2 = _at[slot] + Vector2(drift * moved, -rise * moved)
		var reach: float = anchor.x * grow
		var left: float = at.x - ((size.x - reach) if _flip[slot] == 1 else reach)
		var out: int = _quads * 4
		_quad_rect[out] = left
		_quad_rect[out + 1] = at.y - anchor.y * grow
		_quad_rect[out + 2] = size.x
		_quad_rect[out + 3] = size.y
		_quad_kind[_quads] = kind
		_quad_frame[_quads] = frame
		_quad_flip[_quads] = _flip[slot]
		_quad_age[_quads] = t
		_quad_seed[_quads] = _seed[slot]
		var fade: float = 1.0 - t
		if kind == FLAME:
			fade = clampf((span - age) / maxf(span - float(_emit_ms[kind]), 1.0), 0.0, 1.0)
		_quad_alpha[_quads] = alpha * fade
		_quads += 1
