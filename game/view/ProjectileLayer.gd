class_name ProjectileLayer
extends Node2D
## Draws the projectiles of the runner's published snapshot (assets/art/STYLE.md "Combat effects",
## ADR 0012 section 3, z 40 in ADR 0023 section 2): every live slot is one quad of the effects
## page. A weapon with a row in `LifeSettings.proj_kind` (P882, plan
## `docs/plans/2026-12-01-projectile-look.md`: `breaker_rocket` to the breaker missile, `rocket` to
## the wildcatter rocket) shows the baked body of its kind: the frame of the 16 headings
## (`proj/<kind>/<NN>`, P881) that the shot's move points to, picked as the units pick theirs
## (`UnitLayer.frame_of` of the move's grid angle), turned only by the remainder: the screen angle
## of the move minus the screen angle of that frame's own heading (at most half a step, 11.25
## degrees on the grid; the 2:1 projection stretches it on the screen). The frame is anchored at
## its canvas centre, the body's centre, and drawn `proj_px[kind]` world px wide (its height at the
## frame's aspect), so it scales with the zoom. Every other weapon with a projectile (the cannons
## and guns: tank_cannon, heavy_cannon, turret_gun, redoubt_gun, artillery_gun, arcline_gun,
## burst_stack_gun, sky_needle_gun, and any weapon without a row) is a shell and has no body
## since P886: it is a hot streak (`ShellStreak`, below). A quad stands at
## lerp(prev_proj, proj, alpha) projected by `IsoProjection` (ADR 0023 section 1) and lifted by the
## muzzle height of its weapon (`SpriteLift.muzzle_lift_px`, the `muzzle_lift_px` of the weapon's
## shooter's sheet, from `world_sort`: a shell flies straight and level in Phase 3).
## Whose shell it is does not matter: a slot of owner 0 (a neutral armed unit) is drawn like any.
##
## A slot whose `proj_id` differs from `prev_proj_id` is new in the last tick: it has no heading, so
## it is not drawn until the next tick (ADR 0012's amendment; the muzzle flash covers the 67 ms).
## That also holds for a slot that was freed and launched again in one tick, which has a new id.
## The tick a shell lands its slot is already free in the snapshot, so its last step is not drawn
## either (the impact puff marks the landing).
##
## A projectile on a tile that the local player does not see is not drawn (ADR 0010 section 2): the
## tile is the one of its position in the tick, from `snapshot.cell_of`, so the flag changes per
## tick. `reveal_enemies` draws every one (the perf arena, and tests whose subject is not fog).
##
## The layer reads `runner.snapshot` afresh in every frame and keeps nothing between frames but
## its plan, which `_process` rebuilds from the snapshot, so a new match (another `match_serial`)
## starts from an empty plan. `_process` writes the plan into reused packed arrays and `_draw`
## paints the same arrays, so a frame creates no object. Tests read the plan through `active_count`
## and the accessors `quad_slot`, `quad_position`, `quad_angle` (the remainder turn), `quad_frame`,
## `quad_kind` (`SHELL_KIND` for a shell), `quad_region` and `quad_size` (empty and 0 for a shell:
## no body), and what was painted through `drawn_count`. Only page quads are painted, in one
## `_draw()` from the one page texture, and under reduced effects a shell's two plain lines.
##
## On relief (ADR 0055 section 9, plan P687b) a quad is lifted too, by the lift of its ground point
## (`ReliefField.lift_between`), glided: from frame to frame the drawn lift moves towards the ground
## lift by at most the screen distance the quad travelled, so a shell crossing a cliff edge sinks
## or climbs at 45 degrees instead of jumping, and one on a ramp follows the ramp exactly. The
## glide is the one thing kept between frames, per slot, in packed arrays. With no relief nothing
## of it runs.
##
## Each drawn missile also plans a hot exhaust behind its nozzle (P883, `ProjectileExhaust`): the
## nozzle is `LifeSettings.proj_tail` tiles behind the body's centre along the move, projected as
## the move is (so it follows the body at every heading), and the exhaust follows its quad's fog
## test, so a hidden missile has none and a shell never has one. The layer plans it and
## `paint_exhaust` draws it into the FxUber item of `EffectsLayer` (`projectiles` there), so it
## costs no draw call of this layer's: the exhaust is additive, over the body's tail at z 50.
## `life.reduced` plans none (there is no sprite for it; the body is drawn as before).
##
## Climb and arc (P885b, `ProjectileArc`): a weapon with a row in `LifeSettings.proj_arc` (the
## artillery's lob, the missiles' climb) is drawn `height` px above its ground path, by the share of
## its flight it has flown: `proj_ticks` is the ticks still to fly (ADR 0012's addendum), so the
## layer notes the whole flight when it first sees a projectile id (the launch tick, which it does
## not draw) and divides. The body tilts by the slope of the arc, and a missile's exhaust follows
## the tilted tail. An arc shot also sheds its muzzle lift linearly over the flight, so it comes
## down on its shadow and the impact point. Under the body a soft ground ellipse (`FxShadowCell`, a
## region of the same page) sits at the ground path point, without the muzzle lift or the height,
## smaller and fainter the higher the body is; it is drawn before every body, in the same `_draw`,
## and goes with its quad (fog) and with `life.reduced` (the arc stays: it carries information).
## Direct-fire shells fly flat, keep their muzzle lift and have no shadow.
##
## Shell streak (P886, `ShellStreak`): each drawn shell plans a bright core on its place and, behind
## it along its heading, a streak as long as the distance it flies in `shell_streak_ms` (three
## frames at 60 fps), turned by the arc's tilt like a missile's exhaust, so an artillery shell's
## streak follows its lifted, tilted place. The streak follows its quad's fog test. `paint_exhaust`
## draws them into the FxUber item of `EffectsLayer` (JET quads, additive, like the exhaust: the
## glow needs the shader's heat ramp, and it costs no draw call of this layer's). `life.reduced`
## has no material: `_draw` paints the same two parts as plain lines instead.
##
## Each drawn missile also leaves a soft smoke trail (P884, `ProjectileTrail`): puffs of the baked
## `smoke` strip spawned from the same nozzle as the exhaust (`_plan_trail`, with the arc's lift and
## tilt), a ring per slot that keeps fading after the missile has landed. They are painted by
## `_draw` from the same page, after the shadows and before every body, so a body sits on its trail
## and the layer is still the one draw. A shell has none (its streak is P886's); `life.reduced`
## halves the ring; a hidden missile spawns none and a puff on an unseen tile is not drawn.

const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")
## x and y in world px, then the heading (a missile: the remainder turn, both with the arc's tilt)
## in radians, the arc's height in px, and the shadow: its y, width and alpha (width 0: none).
const FLOATS_PER_QUAD: int = 7
## What `quad_kind` says of a shell quad.
const SHELL_KIND: StringName = &"shell"

@export var runner: MatchRunner
## The sorted world, whose sheets say how high a weapon's muzzle stands; without one the table of
## `SpriteLift` does.
@export var world_sort: WorldSort
## Draws the projectiles on tiles the fog hides too: the perf arena, tests that are not about fog.
@export var reveal_enemies: bool = false
## The unit layer, for a turret's mount on its hull's frame (`Muzzle`); null: the east frame's.
@export var unit_layer: UnitLayer

## The look numbers (`proj_kind`, `proj_px`); the data file when unset.
@export var life: LifeSettings = null

## The shells' streaks of the frame (P886), planned beside the quads and painted by `EffectsLayer`
## (`paint_exhaust`); public for it and the tests.
var shells: ShellStreak = ShellStreak.new()

## The effects page the quads are drawn from (`FxPage`).
var _page: FxPage = FxPage.shared()
## The kinds in `FxPage.PROJ_FACTION` order: a kind's index is `_kinds`'s value.
var _kind_names: Array[StringName] = FxPage.PROJ_FACTION.keys()
## The shell's kind index in the plan, after the missile kinds.
var _shell: int = _kind_names.size()
## Frame `f` of kind `k` on the page, at `k * PROJ_FRAMES + f`, and the screen angle of the heading
## that frame was baked for (by frame; the same for every kind).
var _frame_regions: Array[Rect2] = _frame_table(_page, _kind_names)
var _frame_turn: PackedFloat32Array = _turn_table()
## Per kind, the rect a frame is drawn into (centred, `proj_px` wide), made by `_refresh_kinds`.
var _rects: Array[Rect2] = []
## Per kind, `proj_px` over the frame's own drawn width (1 at the data's defaults): the nozzle's
## offset scales with it, so the exhaust stays on the tail of a body drawn larger or smaller.
var _kind_scale: PackedFloat32Array = PackedFloat32Array()
## The page's UV cell for the exhaust's coded quads, made once (FxRing caches its own the same way).
var _uv: Rect2 = _page.uv_region()
## The soft shadow's region on the page (`FxShadowCell`), and the arc's per-slot state (P885b).
var _shadow_on_page: Rect2 = _page.region(FxPage.effects_key(&"shadow"))
var _arc: ProjectileArc = ProjectileArc.new()
## Per weapon index of the snapshot, its kind's index or `_shell`, made when the tables are read.
var _weapon_kind: PackedInt32Array = PackedInt32Array()
## The plan of the frame: quad `i` is projectile slot `_slots[i]`, drawn of kind `_kinds[i]` (a
## shell is `_shell`) at heading frame `_frames[i]` (0 for a shell) and at the FLOATS_PER_QUAD
## floats from `i * FLOATS_PER_QUAD` of `_geometry`.
var _slots: PackedInt32Array = PackedInt32Array()
var _kinds: PackedByteArray = PackedByteArray()
var _frames: PackedByteArray = PackedByteArray()
var _geometry: PackedFloat32Array = PackedFloat32Array()
var _quads: int = 0
var _drawn: int = 0  ## Quads the last _draw painted.
var _shadows: int = 0  ## Shadows the last _draw painted.
## Per slot, on relief: the projectile id its glide is for, its drawn lift (px) and its last place.
var _glide_id: PackedInt32Array = PackedInt32Array()
var _glide_lift: PackedFloat32Array = PackedFloat32Array()
var _glide_at: PackedVector2Array = PackedVector2Array()
var _mz_id: PackedInt32Array = PackedInt32Array()  ## The shell whose launch offset slot `i` holds.
var _mz_born: PackedInt32Array = PackedInt32Array()  ## The tick its slot first showed it.
var _mz_seen: PackedInt32Array = PackedInt32Array()  ## The shell looked up for slot `i`.
var _mz_off: PackedVector2Array = PackedVector2Array()  ## Muzzle less sim start, ground part.
var _mz_up: PackedFloat32Array = PackedFloat32Array()  ## Its height part (screen y), px.
## The missiles' exhausts of the frame (P883), planned beside the quads, painted by `EffectsLayer`.
var _exhaust: ProjectileExhaust = ProjectileExhaust.new(_kind_names)
## The missiles' smoke trails (P884): a ring per slot, planned beside the quads, painted by `_draw`.
var _trail: ProjectileTrail = ProjectileTrail.new(_kind_names, _page)
## What the tables of the settings were last read for (`_sync_tables`): the settings, whether they
## are reduced, the match and its weapons.
var _read_life: LifeSettings = null
var _read_reduced: bool = false
var _read_serial: int = -1
var _read_weapons: Array[StringName] = []
var _reads: int = 0  ## How often they were read (a test hook): once a match.
var _plain: bool = false  ## The plan was made under reduced effects: `_draw` paints plain lines.


func _init() -> void:
	_rects.resize(_kind_names.size())
	_kind_scale.resize(_kind_names.size())
	_kind_scale.fill(1.0)


func _process(_delta: float) -> void:
	var had_quads: bool = _quads > 0 or _trail.count() > 0
	_plan()
	if had_quads or _quads > 0 or _trail.count() > 0:
		queue_redraw()


## Quads in the plan of the last frame: the live slots of the snapshot that are not new.
func active_count() -> int:
	return _quads


## Quads the last `_draw` painted: the plan of the frame it ran after.
func drawn_count() -> int:
	return _drawn


## Exhausts in the plan of the last frame, and the coded quads `paint_exhaust` last drew (P883).
func exhaust_count() -> int:
	return _exhaust.count() if is_visible_in_tree() else 0


func drawn_exhaust() -> int:
	return _exhaust.drawn()


## The exhaust plan, for the tests.
func exhaust() -> ProjectileExhaust:
	return _exhaust


## The smoke trails (P884), for the tests: `count()` puffs planned, `drawn()` painted by `_draw`.
func trail() -> ProjectileTrail:
	return _trail


## Paints the frame's exhausts, then its shell streaks (P886), into `item` (the FxUber item of
## `EffectsLayer`, material on). Nothing when the layer is hidden. Allocates nothing.
func paint_exhaust(item: CanvasItem) -> void:
	if is_visible_in_tree():
		_exhaust.paint(item, _page.texture(), _uv)
		shells.paint(item, _page.texture(), _uv)
	else:
		_exhaust.skip()
		shells.skip()


## The projectile slot of quad `index`, its centre in layer coordinates (world px), the remainder
## turn of its frame (radians, 0 when the move points exactly along the frame's heading), the
## heading frame (0 to 15), its kind, its region on the page and the size it is drawn at.
func quad_slot(index: int) -> int:
	return _slots[index]


func quad_position(index: int) -> Vector2:
	var at: int = index * FLOATS_PER_QUAD
	return Vector2(_geometry[at], _geometry[at + 1])


func quad_angle(index: int) -> float:
	return _geometry[index * FLOATS_PER_QUAD + 2]


func quad_frame(index: int) -> int:
	return _frames[index]


func quad_kind(index: int) -> StringName:
	var kind: int = _kinds[index]
	return SHELL_KIND if kind == _shell else _kind_names[kind]


func quad_region(index: int) -> Rect2:
	var kind: int = _kinds[index]
	if kind == _shell:
		return Rect2()  # No body: the streak is coded.
	return _frame_regions[kind * FxPage.PROJ_FRAMES + _frames[index]]


## The arc's height above the ground path (px) of quad `index`, its shadow's centre (world px), its
## size (px; 0 wide: none) and its alpha.
func quad_height(index: int) -> float:
	return _geometry[index * FLOATS_PER_QUAD + 3]


func quad_shadow_position(index: int) -> Vector2:
	var at: int = index * FLOATS_PER_QUAD
	return Vector2(_geometry[at], _geometry[at + 4])


func quad_shadow_size(index: int) -> Vector2:
	var wide: float = _geometry[index * FLOATS_PER_QUAD + 5]
	return Vector2(wide, wide * IsoProjection.GROUND_FLATTEN)


func quad_shadow_alpha(index: int) -> float:
	return _geometry[index * FLOATS_PER_QUAD + 6]


## Shadows the last `_draw` painted, and the arc state, for the tests.
func drawn_shadows() -> int:
	return _shadows


func arc() -> ProjectileArc:
	return _arc


func quad_size(index: int) -> Vector2:
	var kind: int = _kinds[index]
	return Vector2.ZERO if kind == _shell else _rects[kind].size


## Plans the quads of the frame from the snapshot. Allocates nothing in steady state: the arrays
## are only resized when the snapshot has more slots than before.
func _plan() -> void:
	_quads = 0
	_exhaust.begin()
	_trail.begin()
	shells.begin()
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	var ids: PackedInt32Array = snap.proj_id
	var prev_ids: PackedInt32Array = snap.prev_proj_id
	var slots: int = mini(ids.size(), prev_ids.size())
	if _slots.size() < slots:
		_grow(slots)
	var field: ReliefField = world_sort.relief if world_sort != null else null
	var lifting: bool = field != null and not field.flat()
	var weapons: PackedInt32Array = snap.proj_weapon
	var prev_x: PackedInt32Array = snap.prev_proj_x
	var prev_y: PackedInt32Array = snap.prev_proj_y
	var cur_x: PackedInt32Array = snap.proj_x
	var cur_y: PackedInt32Array = snap.proj_y
	var aim_x: PackedInt32Array = snap.proj_aim_x
	var aim_y: PackedInt32Array = snap.proj_aim_y
	var ticks: PackedInt32Array = snap.proj_ticks
	var arcs: bool = aim_x.size() >= slots and aim_y.size() >= slots and ticks.size() >= slots
	var alpha: float = runner.alpha()
	var now_ms: int = int(LifeClock.ms(snap, alpha))
	var weapon_count: int = snap.weapon_ids.size()
	var geometry: PackedFloat32Array = _geometry
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts: PackedInt32Array = fog.visible
	var counts_at: int = (player - 1) * fog.cells
	# The scan stops at the last live slot, so a quiet frame costs one count and a fight the
	# slots up to its highest one (the sim hands out the lowest never-used slot first).
	var live: int = slots - ids.count(0)
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	var burning: bool = not settings.reduced
	_plain = not burning
	if live > 0:
		_sync_tables(settings, snap)
	for slot: int in slots:
		if live == 0:
			break
		var id: int = ids[slot]
		if id == 0:
			continue
		live -= 1
		var weapon: int = weapons[slot]
		if id != prev_ids[slot]:
			if arcs:  # New in the last tick: its whole flight is `proj_ticks` now.
				var range_px: float = (
					IsoProjection
					. ground_to_px(cur_x[slot], cur_y[slot])
					. distance_to(IsoProjection.ground_to_px(aim_x[slot], aim_y[slot]))
				)
				_arc.launch(
					slot, id, weapon if weapon < weapon_count else -1, ticks[slot], range_px
				)
			if _mz_seen[slot] != id:  # Once for each new shell, not once for each frame of its tick.
				_mz_seen[slot] = id
				_note_launch(slot, id, snap, weapon, field)
			continue  # No heading yet.
		var kind: int = _weapon_kind[weapon] if weapon < weapon_count else _shell
		var from_x: int = prev_x[slot]
		var from_y: int = prev_y[slot]
		var to_x: int = cur_x[slot]
		var to_y: int = cur_y[slot]
		if fogged and counts[counts_at + snap.cell_of(to_x, to_y)] <= 0:
			continue  # On a tile the local player does not see.
		var out: int = _quads * FLOATS_PER_QUAD
		var place: Vector2 = IsoProjection.ground_to_px(from_x, from_y).lerp(
			IsoProjection.ground_to_px(to_x, to_y), alpha
		)
		var start: Vector2 = Vector2.ZERO  # P896: it leaves the muzzle, then joins the sim's path:
		var up: float = 0.0  # the ground part moves its shadow with it, the height part only the shell.
		if _mz_id[slot] == id:
			var t: float = (
				(float(snap.tick - _mz_born[slot] - 1) + alpha)
				/ float(maxi(settings.muzzle_blend_ticks, 1))
			)
			var rest: float = 1.0 - clampf(t, 0.0, 1.0)
			start = _mz_off[slot] * rest
			up = _mz_up[slot] * rest
		place += start
		geometry[out] = place.x
		var sheet_px: float = world_sort.muzzle_px(weapon) if world_sort != null else 0.0
		var muzzle: float = SpriteLift.muzzle_lift_px(snap.weapon_ids, weapon, sheet_px)
		var high: float = 0.0
		var rise: float = 0.0
		if arcs:
			_arc.adopt(slot, id)
			if _arc.flies(slot):  # An arc shot sheds its muzzle lift as it flies: it lands low.
				var flown: float = _arc.fraction(slot, ticks[slot], alpha)
				high = _arc.height(slot, flown)
				rise = _arc.rise_per_tick(slot, flown) - muzzle * _arc.tick_share(slot)
				muzzle *= 1.0 - flown
		var ground: float = place.y
		if lifting:
			ground -= _glided(
				slot, id, place, field.lift_between(from_x, from_y, to_x, to_y, alpha)
			)
		var y: float = ground - muzzle - high + up
		geometry[out + 1] = y
		geometry[out + 3] = high
		var shadow: Vector2 = (
			_arc.shadow(slot, weapon, high) if burning and high > 0.0 else Vector2.ZERO
		)
		geometry[out + 4] = ground
		geometry[out + 5] = shadow.x
		geometry[out + 6] = shadow.y
		var move_x: float = float(to_x - from_x)
		var move_y: float = float(to_y - from_y)
		var frame: int = 0
		var turn: float = IsoProjection.screen_angle(move_x, move_y)
		if kind != _shell:
			frame = UnitLayer.frame_of(atan2(move_y, move_x), FxPage.PROJ_FRAMES)
			turn = wrapf(turn - _frame_turn[frame], -PI, PI)
			if move_x == 0.0 and move_y == 0.0:
				turn = 0.0  # No move, no heading: the frame of angle 0 as it is, not turned.
		var flat: Vector2 = (
			IsoProjection.ground_to_px(to_x, to_y) - IsoProjection.ground_to_px(from_x, from_y)
		)
		var tilt: float = _arc.tilt(flat, rise)
		geometry[out + 2] = turn + tilt
		if kind == _shell:
			var path: float = Vector2(flat.length(), rise).length()  # The arc's slope adds to it.
			_plan_shell(Vector2(place.x, y), weapon, id, move_x, move_y, path, tilt)
		elif burning and _exhaust.tail_tiles(kind) > 0.0:
			_plan_exhaust(Vector2(place.x, y), kind, id, move_x, move_y, tilt)
		if kind != _shell:
			_plan_trail(
				slot,
				id,
				kind,
				Vector2(place.x, y),
				Vector2(move_x, move_y),
				tilt,
				Vector2i(to_x, to_y),
				now_ms,
				snap
			)
		_slots[_quads] = slot
		_kinds[_quads] = kind
		_frames[_quads] = frame
		_quads += 1
	_trail.plan(now_ms, fogged, counts, counts_at)


## Notes where the shell new in slot `slot` leaves the barrel: the muzzle point of the SHOT that
## launched it (the same weapon, shooter position and aim as the shell's own) minus where the sim
## starts it, lifted by the muzzle height. A shell with no SHOT in this tick's events has none.
## Allocates nothing.
func _note_launch(slot: int, id: int, snap: MatchSnapshot, weapon: int, field: ReliefField) -> void:
	_mz_id[slot] = 0
	var x: int = snap.proj_x[slot]
	var y: int = snap.proj_y[slot]
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if (
			events[at] != World.Event.SHOT
			or events[at + 5] != weapon
			or events[at + 2] != x
			or events[at + 3] != y
			or events[at + 6] != snap.proj_aim_x[slot]
			or events[at + 7] != snap.proj_aim_y[slot]
		):
			continue
		if unit_layer != null:  # Its rows follow this snapshot, for the hull frame of the mount.
			unit_layer.sync_rows()
		var row: int = snap.index_of(events[at + 1])
		if row >= 0 and snap.owner[row] != snap.proj_owner[slot]:
			continue  # Another shooter's shot at the same point and aim.
		var sheet_px: float = world_sort.muzzle_px(weapon) if world_sort != null else 0.0
		var lift: float = SpriteLift.muzzle_lift_px(snap.weapon_ids, weapon, sheet_px)
		var settings: LifeSettings = life if life != null else DEFAULT_LIFE
		var relief: float = float(field.lift_at(x, y)) if field != null else 0.0
		var barrel: Vector2 = Muzzle.barrel(settings, Muzzle.art_id(world_sort, snap, row), lift)
		var mount: Vector2 = Muzzle.mount_of(world_sort, unit_layer, snap, row)
		var muzzle: Vector2 = Muzzle.point(
			x, y, events[at + 6], events[at + 7], barrel, mount, relief
		)
		var ground: Vector2 = IsoProjection.ground_to_px(x, y)
		var on_ground: Vector2 = (
			Muzzle.ground_end(x, y, events[at + 6], events[at + 7], barrel.x)
			- ground
			+ Vector2(mount.x, 0.0)
		)
		_mz_off[slot] = on_ground
		_mz_up[slot] = (muzzle - (ground - Vector2(0.0, lift + relief)) - on_ground).y
		_mz_born[slot] = snap.tick
		_mz_id[slot] = id
		return


## Plans the exhaust of the missile of kind `kind` and projectile `id` at `centre`: the nozzle
## `tail_tiles` (and the rim) behind it along the move (`move_x`, `move_y` milli), as the
## projection shows it, then turned by the body's `tilt`. A missile that did not move has no heading
## and none. Allocates nothing.
func _plan_exhaust(
	centre: Vector2, kind: int, id: int, move_x: float, move_y: float, tilt: float
) -> void:
	var back: Vector2 = _nozzle_back(kind, move_x, move_y, tilt)
	if back != Vector2.ZERO:
		_exhaust.add(centre, back, kind, id)


## The vector from a missile's centre to its nozzle on the screen (`ZERO` for a missile that did
## not move: no heading): `tail_tiles` (and the rim) back along the move, then turned by `tilt`.
func _nozzle_back(kind: int, move_x: float, move_y: float, tilt: float) -> Vector2:
	return ProjectileExhaust.nozzle_back(
		_exhaust.tail_tiles(kind), _exhaust.rim_px(kind), _kind_scale[kind], move_x, move_y, tilt
	)


## Spawns the smoke puffs (P884) of the missile of kind `kind` and projectile `id` in slot `slot`,
## its body at `centre`: from the nozzle `_nozzle_back` finds, over the fog cell of the ground
## under it (the shot's tick position `to` milli, the nozzle `tail_tiles` behind it along the
## move). Also with reduced effects (the ring is halved there). Allocates nothing.
func _plan_trail(
	slot: int,
	id: int,
	kind: int,
	centre: Vector2,
	move: Vector2,
	tilt: float,
	to: Vector2i,
	now_ms: int,
	snap: MatchSnapshot
) -> void:
	var back: Vector2 = _nozzle_back(kind, move.x, move.y, tilt)
	if back == Vector2.ZERO or not _trail.has_trail(kind):
		return
	var milli: float = _exhaust.tail_tiles(kind) * float(World.MILLI_PER_TILE) / move.length()
	var cell: int = snap.cell_of(to.x - roundi(move.x * milli), to.y - roundi(move.y * milli))
	_trail.emit(slot, id, kind, centre + back, cell, now_ms)


## Plans the streak of the shell of weapon index `weapon` and projectile `id` at `place`: back along
## the move as the projection shows it, turned by the body's `tilt`, `path` px of flight per tick.
## A shell that did not move has no heading and none. Allocates nothing.
func _plan_shell(
	place: Vector2, weapon: int, id: int, move_x: float, move_y: float, path: float, tilt: float
) -> void:
	if move_x == 0.0 and move_y == 0.0:
		return
	var along: Vector2 = Vector2(
		IsoProjection.HALF_W * (move_x - move_y), IsoProjection.HALF_H * (move_x + move_y)
	)
	shells.add(place, (-along.normalized()).rotated(tilt), path, weapon, id)


## Reads the tables of `settings` for the weapons of `snap` when any of it is new (row 283): the
## game changes only `reduced` in a match, and a match keeps its weapons. A test that changes
## another number in a running match calls `_read_anew` after it.
func _sync_tables(settings: LifeSettings, snap: MatchSnapshot) -> void:
	if (
		settings == _read_life
		and snap.match_serial == _read_serial
		and settings.reduced == _read_reduced
		and snap.weapon_ids == _read_weapons
	):
		return
	_read_life = settings
	_read_serial = snap.match_serial
	_read_reduced = settings.reduced
	_read_weapons = snap.weapon_ids
	_reads += 1
	_refresh_kinds(settings, snap)


## Has the next plan read the tables of the settings again.
func _read_anew() -> void:
	_read_life = null


## Makes `_rects` (each kind's drawn rect from `proj_px`, the frame's own width at the 2x art
## without a row) and `_weapon_kind` (per weapon index, the kind of its `proj_kind` row, else the
## shell), and has the exhaust, the trail, the arc and the streaks read theirs. Allocates nothing
## once the arrays have their size.
func _refresh_kinds(settings: LifeSettings, snap: MatchSnapshot) -> void:
	for kind: int in _kind_names.size():
		var shown: Vector2 = _frame_regions[kind * FxPage.PROJ_FRAMES].size
		var width: float = settings.proj_px.get(_kind_names[kind], shown.x * WorldSort.ART_SCALE)
		var height: float = width * shown.y / shown.x if shown.x > 0.0 else 0.0
		_rects[kind] = Rect2(-0.5 * width, -0.5 * height, width, height)
		var natural: float = shown.x * WorldSort.ART_SCALE
		_kind_scale[kind] = width / natural if natural > 0.0 else 1.0
	_exhaust.refresh(settings)
	_trail.refresh(settings)
	if _weapon_kind.size() < snap.weapon_ids.size():
		_grow_weapons(snap.weapon_ids.size())
	_arc.refresh(settings, snap)
	shells.refresh(settings, snap)
	for weapon: int in snap.weapon_ids.size():
		var kind: int = _kind_names.find(settings.proj_kind.get(snap.weapon_ids[weapon], &""))
		_weapon_kind[weapon] = kind if kind >= 0 and _drawable(kind) else _shell


## Whether every heading frame of `kind` is on the page: a kind missing any one of them is drawn as
## the shell, never as an empty source rect (which would stretch one texel over the quad).
func _drawable(kind: int) -> bool:
	var first: int = kind * FxPage.PROJ_FRAMES
	for frame: int in FxPage.PROJ_FRAMES:
		if not _frame_regions[first + frame].has_area():
			return false
	return true


## Gives the plan's arrays room for `slots` slots (only when the snapshot has more than before).
func _grow(slots: int) -> void:
	_slots.resize(slots)
	_kinds.resize(slots)
	_frames.resize(slots)
	_geometry.resize(slots * FLOATS_PER_QUAD)
	_glide_id.resize(slots)
	_glide_lift.resize(slots)
	_glide_at.resize(slots)
	_mz_id.resize(slots)
	_mz_born.resize(slots)
	_mz_off.resize(slots)
	_mz_up.resize(slots)
	_mz_seen.resize(slots)
	_exhaust.ensure(slots)
	_trail.ensure(slots, (life if life != null else DEFAULT_LIFE).proj_trail_points)
	shells.ensure(slots)
	_arc.ensure(slots)


func _grow_weapons(count: int) -> void:
	_weapon_kind.resize(count)
	shells.ensure_weapons(count)
	_arc.ensure_weapons(count)


## The lift (px) slot `slot`, projectile `id` at the world px `place`, is drawn at this frame: the
## ground lift `ground` for a projectile the slot did not hold last frame, else its last lift moved
## towards `ground` by at most the distance it travelled since. Allocates nothing.
func _glided(slot: int, id: int, place: Vector2, ground: int) -> float:
	var lift: float = float(ground)
	if _glide_id[slot] == id:
		lift = move_toward(_glide_lift[slot], lift, place.distance_to(_glide_at[slot]))
	_glide_id[slot] = id
	_glide_lift[slot] = lift
	_glide_at[slot] = place
	return lift


func _draw() -> void:
	var page: Texture2D = _page.texture()
	_drawn = 0
	_shadows = 0
	var geometry: PackedFloat32Array = _geometry
	var kinds: PackedByteArray = _kinds
	var frames: PackedByteArray = _frames
	for index: int in _quads:  # The shadows first, under every body.
		var at: int = index * FLOATS_PER_QUAD
		var wide: float = geometry[at + 5]
		if wide > 0.0:
			var tall: float = wide * IsoProjection.GROUND_FLATTEN
			draw_set_transform(Vector2(geometry[at], geometry[at + 4]))
			draw_texture_rect_region(
				page,
				Rect2(-0.5 * wide, -0.5 * tall, wide, tall),
				_shadow_on_page,
				Color(1.0, 1.0, 1.0, geometry[at + 6])
			)
			_shadows += 1
	_trail.paint(self, page)  # The smoke over the shadows and under every body.
	for index: int in _quads:  # A shell has no body: its streak is the shader's, or plain lines.
		var at: int = index * FLOATS_PER_QUAD
		var kind: int = kinds[index]
		draw_set_transform(Vector2(geometry[at], geometry[at + 1]), geometry[at + 2])
		if kind != _shell:
			draw_texture_rect_region(
				page, _rects[kind], _frame_regions[kind * FxPage.PROJ_FRAMES + frames[index]]
			)
			_drawn += 1
	if _plain:  # No material under reduced effects; the coded streaks are `EffectsLayer`'s.
		shells.paint_plain(self)


## The page region of every frame of every kind, kind-major (`_frame_regions`).
static func _frame_table(page: FxPage, kind_names: Array[StringName]) -> Array[Rect2]:
	var table: Array[Rect2] = []
	for kind: StringName in kind_names:
		for frame: int in FxPage.PROJ_FRAMES:
			table.append(page.proj_region(kind, frame))
	return table


## The screen angle of each frame's heading: the grid angle `frame` was baked for (`d06` faces +x,
## a step is a 16th of a turn), as the projection shows it.
static func _turn_table() -> PackedFloat32Array:
	var turns: PackedFloat32Array = PackedFloat32Array()
	for frame: int in FxPage.PROJ_FRAMES:
		var grid: float = float(frame - UnitLayer.D_EAST) * TAU / FxPage.PROJ_FRAMES
		turns.append(IsoProjection.screen_angle(cos(grid), sin(grid)))
	return turns
