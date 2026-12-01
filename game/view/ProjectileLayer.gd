class_name ProjectileLayer
extends Node2D
## Draws the projectiles of the runner's published snapshot (assets/art/STYLE.md "Combat effects",
## ADR 0012 section 3, z 40 in ADR 0023 section 2): every live slot is one quad of the effects
## atlas, the SHELL region for a shot of any weapon but a rocket, the ROCKET region for the two
## launchers' (`rocket` and `breaker_rocket`; the weapon is `weapon_ids[proj_weapon]`). A quad
## stands at lerp(prev_proj, proj, alpha) projected by `IsoProjection` (ADR 0023 section 1) and
## lifted by the muzzle height of its weapon (`SpriteLift.muzzle_lift_px`, the `muzzle_lift_px` of
## the weapon's shooter's sheet, from `world_sort`: a shell flies straight and level in Phase 3),
## turned along the move from prev_proj to proj as that move looks on the screen, and is as big in
## world px as its region, so it scales with the zoom.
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
## and the accessors `quad_slot`, `quad_position`, `quad_angle` and `quad_region`, and what was
## painted through `drawn_count`. Only atlas quads are painted, in one `_draw()`.
##
## On relief (ADR 0055 section 9, plan P687b) a quad is lifted too, by the lift of its ground point
## (`ReliefField.lift_between`), glided: from frame to frame the drawn lift moves towards the ground
## lift by at most the screen distance the quad travelled, so a shell crossing a cliff edge sinks
## or climbs at 45 degrees instead of jumping, and one on a ramp follows the ramp exactly. The
## glide is the one thing kept between frames, per slot, in packed arrays. With no relief nothing
## of it runs.

## Regions of the atlas in the px of the imported texture (STYLE.md: SHELL 84,60,16,8 and ROCKET
## 84,72,36,12). Each sprite sits at the centre of its region and faces east.
const SHELL_REGION: Rect2 = Rect2(84.0, 60.0, 16.0, 8.0)
## The names of the two regions on the effects page (`FxPage.effects_key`), packed and read by them.
const PAGE_SHELL: StringName = &"shell"
const PAGE_ROCKET: StringName = &"rocket"
const ROCKET_REGION: Rect2 = Rect2(84.0, 72.0, 36.0, 12.0)
## Where a quad lands relative to its centre: the region's size, centred (no scaling).
const SHELL_QUAD: Rect2 = Rect2(-8.0, -4.0, 16.0, 8.0)
const ROCKET_QUAD: Rect2 = Rect2(-18.0, -6.0, 36.0, 12.0)
## The two weapons drawn as a rocket (P117d): the Wildcatters' and the Breakers' launchers.
const ROCKET_ID: StringName = &"rocket"
const BREAKER_ROCKET_ID: StringName = &"breaker_rocket"
const KIND_SHELL: int = 0
const KIND_ROCKET: int = 1
## PROOF (P880, docs/plans/2026-12-01-projectile-look.md): the Breakers' missile is drawn as a lit,
## shaded body with a hot exhaust, a fading smoke trail and a ground shadow, in code. The final
## look is artgen frames plus the uber shader (rows P881-P885); this only shows the direction.
const KIND_BREAKER: int = 2
const TRAIL_POINTS: int = 14
const TRAIL_STEP_PX: float = 5.0
const BODY_LEN: float = 30.0
const BODY_R: float = 3.4
const FLOATS_PER_QUAD: int = 3  ## x and y in world px, then the heading in radians.

@export var runner: MatchRunner
## The sorted world, whose sheets say how high a weapon's muzzle stands; without one the table of
## `SpriteLift` does.
@export var world_sort: WorldSort
## Draws the projectiles on tiles the fog hides too: the perf arena, tests that are not about fog.
@export var reveal_enemies: bool = false

## The effects page the quads are drawn from (`FxPage`), and the two regions on it.
var _page: FxPage = FxPage.shared()
var _shell_on_page: Rect2 = _page.region(FxPage.effects_key(PAGE_SHELL))
var _rocket_on_page: Rect2 = _page.region(FxPage.effects_key(PAGE_ROCKET))
## The plan of the frame: quad `i` is projectile slot `_slots[i]`, drawn of kind `_kinds[i]` at the
## FLOATS_PER_QUAD floats from `i * FLOATS_PER_QUAD` of `_geometry`.
var _slots: PackedInt32Array = PackedInt32Array()
var _kinds: PackedByteArray = PackedByteArray()
var _geometry: PackedFloat32Array = PackedFloat32Array()
var _quads: int = 0
var _drawn: int = 0  ## Quads the last _draw painted.
## Per slot, on relief: the projectile id its glide is for, its drawn lift (px) and its last place.
var _glide_id: PackedInt32Array = PackedInt32Array()
var _glide_lift: PackedFloat32Array = PackedFloat32Array()
var _glide_at: PackedVector2Array = PackedVector2Array()
## Proof: per slot a ring of the last TRAIL_POINTS places, how many it holds and the next to write.
var _trail: PackedVector2Array = PackedVector2Array()
var _trail_id: PackedInt32Array = PackedInt32Array()
var _trail_n: PackedInt32Array = PackedInt32Array()
var _trail_head: PackedInt32Array = PackedInt32Array()


func _process(_delta: float) -> void:
	var had_quads: bool = _quads > 0
	_plan()
	if had_quads or _quads > 0:
		queue_redraw()


## Quads in the plan of the last frame: the live slots of the snapshot that are not new.
func active_count() -> int:
	return _quads


## Quads the last `_draw` painted: the plan of the frame it ran after.
func drawn_count() -> int:
	return _drawn


## The projectile slot of quad `index`, its centre in layer coordinates (world px), its heading
## (east is 0) and its atlas region.
func quad_slot(index: int) -> int:
	return _slots[index]


func quad_position(index: int) -> Vector2:
	var at: int = index * FLOATS_PER_QUAD
	return Vector2(_geometry[at], _geometry[at + 1])


func quad_angle(index: int) -> float:
	return _geometry[index * FLOATS_PER_QUAD + 2]


func quad_region(index: int) -> Rect2:
	return ROCKET_REGION if _kinds[index] == KIND_ROCKET else SHELL_REGION


## Plans the quads of the frame from the snapshot. Allocates nothing in steady state: the arrays
## are only resized when the snapshot has more slots than before.
func _plan() -> void:
	_quads = 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	var ids: PackedInt32Array = snap.proj_id
	var prev_ids: PackedInt32Array = snap.prev_proj_id
	var slots: int = mini(ids.size(), prev_ids.size())
	if _slots.size() < slots:
		_slots.resize(slots)
		_kinds.resize(slots)
		_geometry.resize(slots * FLOATS_PER_QUAD)
		_glide_id.resize(slots)
		_glide_lift.resize(slots)
		_glide_at.resize(slots)
		_trail.resize(slots * TRAIL_POINTS)
		_trail_id.resize(slots)
		_trail_n.resize(slots)
		_trail_head.resize(slots)
	var field: ReliefField = world_sort.relief if world_sort != null else null
	var lifting: bool = field != null and not field.flat()
	var weapons: PackedInt32Array = snap.proj_weapon
	var prev_x: PackedInt32Array = snap.prev_proj_x
	var prev_y: PackedInt32Array = snap.prev_proj_y
	var cur_x: PackedInt32Array = snap.proj_x
	var cur_y: PackedInt32Array = snap.proj_y
	var weapon_ids: Array[StringName] = snap.weapon_ids
	var rocket: int = weapon_ids.find(ROCKET_ID)  # -1 without one: no slot is a rocket.
	var breaker: int = weapon_ids.find(BREAKER_ROCKET_ID)
	var alpha: float = runner.alpha()
	var geometry: PackedFloat32Array = _geometry
	var player: int = FogLayer.local_player_of(runner)
	var fog: FogGrid = snap.fog
	var fogged: bool = not reveal_enemies and FogLayer.covers(fog, player)
	var counts: PackedInt32Array = fog.visible
	var counts_at: int = (player - 1) * fog.cells
	# The scan stops at the last live slot, so a quiet frame costs one count and a fight the
	# slots up to its highest one (the sim hands out the lowest never-used slot first).
	var live: int = slots - ids.count(0)
	for slot: int in slots:
		if live == 0:
			break
		var id: int = ids[slot]
		if id == 0:
			continue
		live -= 1
		if id != prev_ids[slot]:
			continue  # New in the last tick: no heading yet.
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
		geometry[out] = place.x
		var weapon: int = weapons[slot]
		var sheet_px: float = world_sort.muzzle_px(weapon) if world_sort != null else 0.0
		var y: float = place.y - SpriteLift.muzzle_lift_px(weapon_ids, weapon, sheet_px)
		if lifting:
			y -= _glided(slot, id, place, field.lift_between(from_x, from_y, to_x, to_y, alpha))
		geometry[out + 1] = y
		geometry[out + 2] = IsoProjection.screen_angle(float(to_x - from_x), float(to_y - from_y))
		_slots[_quads] = slot
		_kinds[_quads] = KIND_SHELL
		if weapon == breaker:
			_kinds[_quads] = KIND_BREAKER
			_push_trail(slot, id, Vector2(geometry[out], y))
		elif weapon == rocket:
			_kinds[_quads] = KIND_ROCKET
		_quads += 1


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


## Proof: adds `at` to slot `slot`'s trail ring when it moved TRAIL_STEP_PX from the last point.
func _push_trail(slot: int, id: int, at: Vector2) -> void:
	if _trail_id[slot] != id:
		_trail_id[slot] = id
		_trail_n[slot] = 0
		_trail_head[slot] = 0
	var n: int = _trail_n[slot]
	var head: int = _trail_head[slot]
	if n > 0:
		var last: int = slot * TRAIL_POINTS + (head + TRAIL_POINTS - 1) % TRAIL_POINTS
		if _trail[last].distance_to(at) < TRAIL_STEP_PX:
			return
	_trail[slot * TRAIL_POINTS + head] = at
	_trail_head[slot] = (head + 1) % TRAIL_POINTS
	_trail_n[slot] = mini(n + 1, TRAIL_POINTS)


## Proof: the Breaker missile at quad `index`: shadow on the ground, a smoke trail, then a body of
## shaded strips (light from the upper left of the screen), nose, fins, a warm band and the exhaust.
func _draw_breaker(index: int) -> void:
	var at: int = index * FLOATS_PER_QUAD
	var slot: int = _slots[index]
	var centre: Vector2 = Vector2(_geometry[at], _geometry[at + 1])
	var angle: float = _geometry[at + 2]
	# Smoke trail, oldest first, in layer coordinates (the transform is reset for it).
	draw_set_transform(Vector2.ZERO, 0.0)
	var n: int = _trail_n[slot]
	var head: int = _trail_head[slot]
	var back: Vector2 = Vector2.from_angle(angle + PI) * (BODY_LEN * 0.5)
	for k: int in n:
		var p: Vector2 = _trail[slot * TRAIL_POINTS + (head - n + k + TRAIL_POINTS) % TRAIL_POINTS]
		var t: float = float(k + 1) / float(n + 1)  # 0 old .. 1 new
		var grow: float = 1.2 + (1.0 - t) * 4.5
		draw_circle(p + back, grow, Color(0.62, 0.6, 0.57, 0.6 * t))
		draw_circle(p + back, grow * 0.55, Color(0.82, 0.8, 0.76, 0.4 * t))
	# Ground shadow: a flat ellipse straight below, softer than the body.
	var shadow: Vector2 = centre + Vector2(0.0, 13.0)
	draw_set_transform(shadow, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 6.0, Color(0.0, 0.0, 0.0, 0.16))
	draw_circle(Vector2.ZERO, 3.8, Color(0.0, 0.0, 0.0, 0.16))
	# Body, foreshortened along its length by how much it points at or away from the camera.
	var fore: float = lerpf(0.78, 1.0, absf(cos(angle)))
	draw_set_transform(centre, angle, Vector2(fore, 1.0))
	var h: float = BODY_LEN * 0.5
	var r: float = BODY_R
	# The light comes from the upper left: the strip towards screen-up is lit, so which side of the
	# body that is depends on the heading.
	var flip: float = 1.0 if absf(angle) > PI * 0.5 else -1.0
	var tones: Array[Color] = [
		Color("#3F4952"), Color("#6C7883"), Color("#A9B4BE"), Color("#D6DEE5")
	]
	for strip: int in 4:
		var y0: float = (-r + 2.0 * r * float(strip) / 4.0) * flip
		var y1: float = (-r + 2.0 * r * float(strip + 1) / 4.0) * flip
		draw_rect(Rect2(-h + 3.0, minf(y0, y1), BODY_LEN - 11.0, absf(y1 - y0)), tones[strip])
	# Warm band and a thin dark seam.
	draw_rect(Rect2(-h + 9.0, -r, 3.0, 2.0 * r), Color("#E0891B"))
	draw_rect(Rect2(h - 12.0, -r, 1.0, 2.0 * r), Color(0.1, 0.12, 0.14, 0.55))
	# Nose: an ogive of three steps, the tip dark.
	var nose: PackedVector2Array = PackedVector2Array(
		[
			Vector2(h - 8.0, -r),
			Vector2(h - 3.0, -r * 0.7),
			Vector2(h + 3.0, 0.0),
			Vector2(h - 3.0, r * 0.7),
			Vector2(h - 8.0, r)
		]
	)
	draw_colored_polygon(nose, Color("#8793A0"))
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(h - 1.0, -r * 0.35), Vector2(h + 3.0, 0.0), Vector2(h - 1.0, r * 0.35)]
		),
		Color("#2A3138")
	)
	# Tail fins: two swept wedges, one each side.
	for side: float in [-1.0, 1.0]:
		var fin: PackedVector2Array = PackedVector2Array(
			[
				Vector2(-h + 3.0, r * side),
				Vector2(-h + 9.0, r * side),
				Vector2(-h - 1.0, (r + 3.2) * side)
			]
		)
		draw_colored_polygon(fin, Color("#3F4952"))
	# Exhaust: a bright core, a warm halo and a short flame, soft and hot rather than outlined.
	var tail: Vector2 = Vector2(-h - 0.5, 0.0)
	draw_circle(tail, 6.5, Color(1.0, 0.55, 0.12, 0.16))
	draw_circle(tail, 4.4, Color(1.0, 0.62, 0.15, 0.30))
	draw_colored_polygon(
		PackedVector2Array(
			[tail + Vector2(1.0, -2.2), tail + Vector2(-9.0, 0.0), tail + Vector2(1.0, 2.2)]
		),
		Color(1.0, 0.7, 0.2, 0.85)
	)
	draw_circle(tail + Vector2(-0.5, 0.0), 2.3, Color(1.0, 0.95, 0.75, 1.0))


func _draw() -> void:
	var page: Texture2D = _page.texture()
	_drawn = 0
	var geometry: PackedFloat32Array = _geometry
	var kinds: PackedByteArray = _kinds
	for index: int in _quads:
		var at: int = index * FLOATS_PER_QUAD
		if kinds[index] == KIND_BREAKER:
			_draw_breaker(index)
			_drawn += 1
			continue
		draw_set_transform(Vector2(geometry[at], geometry[at + 1]), geometry[at + 2])
		if kinds[index] == KIND_ROCKET:
			draw_texture_rect_region(page, ROCKET_QUAD, _rocket_on_page)
		else:
			draw_texture_rect_region(page, SHELL_QUAD, _shell_on_page)
		_drawn += 1
