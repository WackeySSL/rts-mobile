class_name BombFall
extends RefCounted
## The falling bombs of `EffectsLayer` (P887, plan `docs/plans/2026-12-01-projectile-look.md`
## section 2, point 7). A bomber's weapon is hitscan: its SHOT hurts the target in the tick it is
## fired and lands no IMPACT, and until now it drew the tracer line of any hitscan shot. A weapon
## with a row in `LifeSettings.bomb_kind` draws a bomb instead: the baked body of that kind (P881,
## `proj/<kind>/<NN>` on the effects page, as `ProjectileLayer`'s missiles) falls from under the
## bomber to the target's ground point over `bomb_fall_ms` of match time. It moves level at a steady
## pace from the release point to the target (the ground track) and drops, slowly at first: its
## height over the target's ground is the release height times 1 - t ^ `bomb_drop_power` (1.5), t
## the share of the fall gone, so it leaves the belly at once and does not fly level for long. The
## release height is the bomber's own (`fly_px` of its sheet, or `AirLayer`'s default), so the bomb
## leaves the hull where the hull is drawn. The target's own effects (its hit flash, its death's
## burst) start at the landing, `delay_ms` after the SHOT; its health bar and the kill stay at the
## release, where the sim has them.
##
## The body shows its heading: the frame of the 16 whose grid heading is nearest to the ground
## track's (`UnitLayer.frame_of`), turned by the remainder of the track's screen angle (at most half
## a step), and it tumbles slightly: `bomb_tumble_deg` either way, one swing over the fall, from a
## phase of its effect's look. A drop straight down (no ground track) faces `d06`. The frame is
## drawn `proj_px[kind]` world px wide, centred, at its frame's aspect.
##
## The effect lives in a slot of `EffectsLayer`'s ring (`Kind.BOMB`), which keeps its ends and its
## drop; this class keeps, per slot, the frame and the turn, and plans and draws the frame's quads.
## The packed arrays are sized by the ring: nothing is made in a frame. The fog rule is the
## layer's: a bomb is born only where the local player sees the target's tile.

const FLOATS_PER_QUAD: int = 3  ## x, y and the turn in radians.

## Per kind of `FxPage.PROJ_FACTION`, its 16 frames' regions on the page, kind-major.
var _regions: Array[Rect2] = []
## The screen angle of each frame's heading (`d06` faces grid +x).
var _frame_turn: PackedFloat32Array = PackedFloat32Array()
var _kind_names: Array[StringName] = FxPage.PROJ_FACTION.keys()
## Per kind, the rect a frame is drawn into (`proj_px` wide, centred).
var _rects: Array[Rect2] = []
## Per slot of the ring: the kind (an index of `_kind_names`), the frame, the remainder turn and
## the tumble's phase.
var _slot_kind: PackedByteArray = PackedByteArray()
var _slot_frame: PackedByteArray = PackedByteArray()
var _slot_turn: PackedFloat32Array = PackedFloat32Array()
var _slot_phase: PackedFloat32Array = PackedFloat32Array()
## The frame's plan: per quad x, y and turn, and its region index (kind * 16 + frame).
var _plan: PackedFloat32Array = PackedFloat32Array()
var _plan_region: PackedInt32Array = PackedInt32Array()
var _plan_kind: PackedByteArray = PackedByteArray()
var _quads: int = 0
var _drawn: int = 0
var _tumble: float = 0.0  ## Radians, `bomb_tumble_deg`.
var _power: float = 1.5  ## `bomb_drop_power`.


func _init(page: FxPage = FxPage.shared()) -> void:
	for kind: StringName in _kind_names:
		for frame: int in FxPage.PROJ_FRAMES:
			_regions.append(page.proj_region(kind, frame))
	for frame: int in FxPage.PROJ_FRAMES:
		var grid: float = float(frame - UnitLayer.D_EAST) * TAU / FxPage.PROJ_FRAMES
		_frame_turn.append(IsoProjection.screen_angle(cos(grid), sin(grid)))
	_rects.resize(_kind_names.size())
	refresh(null)


## Gives the slot and plan arrays room for a ring of `slots` slots.
func resize(slots: int) -> void:
	_slot_kind.resize(slots)
	_slot_frame.resize(slots)
	_slot_turn.resize(slots)
	_slot_phase.resize(slots)
	_plan.resize(slots * FLOATS_PER_QUAD)
	_plan_region.resize(slots)
	_plan_kind.resize(slots)
	_quads = 0


## Reads the sizes and the tumble from `life` (the data file when null).
func refresh(life: LifeSettings) -> void:
	var settings: LifeSettings = life if life != null else EffectsLayer.DEFAULT_LIFE
	_tumble = deg_to_rad(settings.bomb_tumble_deg)
	_power = settings.bomb_drop_power
	for kind: int in _kind_names.size():
		var shown: Vector2 = _regions[kind * FxPage.PROJ_FRAMES].size
		var width: float = settings.proj_px.get(_kind_names[kind], shown.x * WorldSort.ART_SCALE)
		var height: float = width * shown.y / shown.x if shown.x > 0.0 else 0.0
		_rects[kind] = Rect2(-0.5 * width, -0.5 * height, width, height)


## The index of kind `kind` among the page's projectile kinds, -1 for none or one whose 16 frames
## are not all on the page (it is not drawn: the layer keeps its tracer).
func kind_index(kind: StringName) -> int:
	var index: int = _kind_names.find(kind)
	if index < 0:
		return -1
	for frame: int in FxPage.PROJ_FRAMES:
		if not _regions[index * FxPage.PROJ_FRAMES + frame].has_area():
			return -1
	return index


## Sets the body of slot `slot`: kind `kind` (`kind_index`), heading along the ground track from
## `from` to `to` (milli-tiles), its tumble's phase from `look`.
func set_slot(slot: int, kind: int, from: Vector2, to: Vector2, look: int) -> void:
	var track: Vector2 = to - from
	var frame: int = UnitLayer.D_EAST
	var turn: float = 0.0
	if track != Vector2.ZERO:
		frame = UnitLayer.frame_of(atan2(track.y, track.x), FxPage.PROJ_FRAMES)
		turn = angle_difference(_frame_turn[frame], IsoProjection.screen_angle(track.x, track.y))
	_slot_kind[slot] = kind
	_slot_frame[slot] = frame
	_slot_turn[slot] = turn
	_slot_phase[slot] = float(posmod(look, 360)) * TAU / 360.0


## Empties the frame's plan.
func begin() -> void:
	_quads = 0


## Plans slot `slot`'s bomb a share `t` (0 to 1) into its fall from the ground point `from` (world
## px) to `to`, `drop` px above the ground at the release.
func plan(slot: int, from: Vector2, to: Vector2, drop: float, t: float) -> void:
	var at: int = _quads * FLOATS_PER_QUAD
	var place: Vector2 = from.lerp(to, t) - Vector2(0.0, drop * (1.0 - pow(t, _power)))
	_plan[at] = place.x
	_plan[at + 1] = place.y
	_plan[at + 2] = _slot_turn[slot] + _tumble * sin(TAU * t + _slot_phase[slot])
	var kind: int = _slot_kind[slot]
	_plan_kind[_quads] = kind
	_plan_region[_quads] = kind * FxPage.PROJ_FRAMES + _slot_frame[slot]
	_quads += 1


## Paints the plan on `item` from `page`, each quad turned about its centre, and puts the
## transform back.
func draw(item: CanvasItem, page: Texture2D) -> void:
	_drawn = 0
	for index: int in _quads:
		var at: int = index * FLOATS_PER_QUAD
		item.draw_set_transform(Vector2(_plan[at], _plan[at + 1]), _plan[at + 2])
		item.draw_texture_rect_region(
			page, _rects[_plan_kind[index]], _regions[_plan_region[index]]
		)
		_drawn += 1
	if _drawn > 0:
		item.draw_set_transform(Vector2.ZERO, 0.0)


func count() -> int:
	return _quads


func drawn() -> int:
	return _drawn


## Quad `index` of the plan: its centre in world px, its turn (radians), its frame (0 to 15) and
## the size it is drawn at.
func position(index: int) -> Vector2:
	return Vector2(_plan[index * FLOATS_PER_QUAD], _plan[index * FLOATS_PER_QUAD + 1])


func turn(index: int) -> float:
	return _plan[index * FLOATS_PER_QUAD + 2]


func frame(index: int) -> int:
	return _plan_region[index] % FxPage.PROJ_FRAMES


func size(index: int) -> Vector2:
	return _rects[_plan_kind[index]].size


## How long after its SHOT weapon `weapon` of `snap` lands: `bomb_fall_ms` for a weapon with a
## `bomb_kind` row, 0 for any other. The effects at the target (its hit, its death's burst) start
## then (`EffectsLayer`, `HitFx`); the damage and a kill are the sim's, at the release.
static func delay_ms(snap: MatchSnapshot, weapon: int, life: LifeSettings) -> int:
	var settings: LifeSettings = life if life != null else EffectsLayer.DEFAULT_LIFE
	if weapon < 0 or weapon >= snap.weapon_ids.size():
		return 0
	return settings.bomb_fall_ms if settings.bomb_kind.has(snap.weapon_ids[weapon]) else 0


## The release height of a bomb of the shooter in row `row` of `snap`: how high its hull hovers
## (`fly_px` of its sheet in `world_sort`, `low_fly_px` for a low flyer), `AirLayer`'s default
## without a sheet or a row.
static func release_px(snap: MatchSnapshot, world_sort: WorldSort, row: int) -> float:
	if row < 0 or row >= snap.type_index.size():
		return AirLayer.DEFAULT_FLY_PX
	var type: int = snap.type_index[row]
	var low: bool = (
		type < snap.type_layer_bit.size() and (snap.type_layer_bit[type] == World.Layer.LOW_AIR)
	)
	var px: int = 0
	if world_sort != null and type >= 0 and type < snap.type_ids.size():
		var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
		if sheet != null:
			px = sheet.low_fly_px if low else sheet.fly_px
	if px > 0:
		return float(px)
	return AirLayer.DEFAULT_LOW_FLY_PX if low else AirLayer.DEFAULT_FLY_PX
