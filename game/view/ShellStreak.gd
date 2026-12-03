class_name ShellStreak
extends RefCounted
## The hot streak of the shells (P886, plan `docs/plans/2026-12-01-projectile-look.md` section 2
## point 6): a shell is no body but a small bright core on its position and, behind it along its
## heading, a short orange streak that fades towards its tail, and no outline. Three coded quads of
## the FX uber shader, painted additive into the FxUber item that `EffectsLayer` owns, so a shell
## costs no draw call of its own, in this order: the glow (`FxShade.Mode.GLOW`, the data's orange,
## an ellipse over the streak's length, which gives the streak its colour: a flame alone saturates
## to white-yellow at this size), the streak (`Mode.JET`, a flame lying down with its base at
## u = 0, hot at the base, cooled by `LifeSettings.shell_age`) and the core (a shorter, fatter JET
## at age 0, white-yellow). `ProjectileLayer` plans one per
## drawn shell (`begin`, `add`: the shell's place, the screen direction back along its move, the
## move's length on the screen) and the layer paints them with the exhausts of the missiles.
## A shell's streak is the distance it flies in `LifeSettings.shell_streak_ms` (three frames at 60
## fps) behind it, so it reads as motion, held between the class's shortest and longest length.
## The class of a weapon (`proj_shell`, else `shell_default`) gives the sizes: the AA class is
## thinner, brighter and hotter. Reduced effects have no material: `paint_plain` draws the same two
## parts as plain lines. Planning and painting allocate nothing once `ensure` and `ensure_weapons`
## have sized the arrays. View code only.

enum Part { GLOW, STREAK, CORE }

## Floats per weapon in the table: the streak's width, alpha, shortest and longest length, the
## core's length, width and alpha, the streak's age, and the glow's width and alpha.
const STRIDE: int = 10
const PARTS: int = 3  ## Coded quads of one shell.
const SEED_CORE: int = 97  ## Added to the seed byte, so the core's noise is not the streak's.
## How much of the core's length lies ahead of the shell's position (the rest is behind it): the
## shader's flame fades in over its base, so the bright body of the core is put on the position.
const CORE_AHEAD: float = 0.3
## The ramp stops the plain lines take (`LifeSettings.flame_ramp`): orange and white-yellow.
const RAMP_STREAK: int = 2
const RAMP_CORE: int = 4

var _table: PackedFloat32Array = PackedFloat32Array()
var _weapons: int = 0
var _share: float = 0.0  ## Ticks the streak covers: `shell_streak_ms` times the tick rate.
var _ramp_streak: Color = Color.WHITE
var _ramp_core: Color = Color.WHITE
var _count: int = 0
var _drawn: int = 0
## Per shell: its place (layer px), the screen angle pointing back from it, the length of its
## streak (px), its weapon index and its seed byte.
var _head: PackedVector2Array = PackedVector2Array()
var _back: PackedFloat32Array = PackedFloat32Array()
var _length: PackedFloat32Array = PackedFloat32Array()
var _weapon: PackedInt32Array = PackedInt32Array()
var _seed: PackedByteArray = PackedByteArray()


## Room for `slots` shells (the layer's `_grow`, when the snapshot has more slots than before).
func ensure(slots: int) -> void:
	_head.resize(slots)
	_back.resize(slots)
	_length.resize(slots)
	_weapon.resize(slots)
	_seed.resize(slots)


## Room for `weapons` weapons in the table (the layer's `_grow_weapons`).
func ensure_weapons(weapons: int) -> void:
	_table.resize(weapons * STRIDE)


## Fills the table from `settings` for the weapons of `snap`: each weapon's class is its
## `proj_shell` row, else `shell_default`; a class without rows has sizes 0 and draws nothing.
## Allocates nothing.
func refresh(settings: LifeSettings, snap: MatchSnapshot) -> void:
	_weapons = snap.weapon_ids.size()
	_share = float(settings.shell_streak_ms) * Sim.TICK_RATE / 1000.0
	var ramp: PackedColorArray = settings.flame_ramp
	_ramp_streak = ramp[RAMP_STREAK]
	_ramp_core = ramp[RAMP_CORE]
	for weapon: int in _weapons:
		var shell: StringName = settings.proj_shell.get(
			snap.weapon_ids[weapon], settings.shell_default
		)
		var streak: Vector4 = settings.shell_streak.get(shell, Vector4.ZERO)
		var core: Vector3 = settings.shell_core.get(shell, Vector3.ZERO)
		var glow: Vector2 = settings.shell_glow.get(shell, Vector2.ZERO)
		var at: int = weapon * STRIDE
		_table[at] = streak.x
		_table[at + 1] = streak.y
		_table[at + 2] = streak.z
		_table[at + 3] = streak.w
		_table[at + 4] = core.x
		_table[at + 5] = core.y
		_table[at + 6] = core.z
		_table[at + 7] = settings.shell_age.get(shell, 0.0)
		_table[at + 8] = glow.x
		_table[at + 9] = glow.y


## Starts a frame's plan.
func begin() -> void:
	_count = 0


## Plans the streak of a shell of weapon index `weapon` at `head` (layer px) whose move this tick
## is `step_px` long on the screen, `back` the unit vector pointing from the shell back along its
## heading (already turned by the arc's tilt). A weapon the table does not know, or a move of 0
## (no heading), plans nothing. `seed_byte` varies the noise from one shell to the next.
func add(head: Vector2, back: Vector2, step_px: float, weapon: int, seed_byte: int) -> void:
	if weapon < 0 or weapon >= _weapons or step_px <= 0.0:
		return
	var at: int = weapon * STRIDE
	_head[_count] = head
	_back[_count] = back.angle()
	_length[_count] = clampf(step_px * _share, _table[at + 2], _table[at + 3])
	_weapon[_count] = weapon
	_seed[_count] = seed_byte & 255
	_count += 1


## Shells in the plan, and the coded quads (`paint`) or lines (`paint_plain`) the last paint drew.
func count() -> int:
	return _count


func drawn() -> int:
	return _drawn


## A paint that draws nothing (the layer is hidden, or reduced effects for the coded one).
func skip() -> void:
	_drawn = 0


## The shell's place (layer px), the screen angle pointing back from it, the length of its streak
## (px) and its weapon index.
func head(index: int) -> Vector2:
	return _head[index]


func back_angle(index: int) -> float:
	return _back[index]


func length(index: int) -> float:
	return _length[index]


func weapon(index: int) -> int:
	return _weapon[index]


## Whether part `part` of shell `index` is drawn: its size and alpha are above 0.
func part_drawn(index: int, part: int) -> bool:
	var at: int = _weapon[index] * STRIDE
	if part == Part.GLOW:
		return _table[at + 8] > 0.0 and _table[at + 9] > 0.0 and _length[index] > 0.0
	if part == Part.STREAK:
		return _table[at] > 0.0 and _table[at + 1] > 0.0 and _length[index] > 0.0
	return _table[at + 4] > 0.0 and _table[at + 5] > 0.0 and _table[at + 6] > 0.0


## The vertex colour part `part` of shell `index` is drawn with (`FxShade.encode`): the streak is
## cooled by the class's age, the core is the hottest stop.
func part_code(index: int, part: int) -> Color:
	var at: int = _weapon[index] * STRIDE
	var seed_byte: int = _seed[index]
	if part == Part.GLOW:
		return FxShade.encode(FxShade.Mode.GLOW, 0.0, seed_byte, _table[at + 9])
	if part == Part.STREAK:
		return FxShade.encode(FxShade.Mode.JET, _table[at + 7], seed_byte, _table[at + 1])
	return FxShade.encode(FxShade.Mode.JET, 0.0, (seed_byte + SEED_CORE) & 255, _table[at + 6])


## The rect of part `part` of shell `index` in the transform at its place turned by `back_angle`:
## a jet from its base at x = 0 along +x (back). The core's base lies `CORE_AHEAD` of its length
## ahead of the place.
func part_rect(index: int, part: int) -> Rect2:
	var at: int = _weapon[index] * STRIDE
	if part == Part.GLOW:  # The ellipse inscribed in it runs from the place to the tail.
		return Rect2(0.0, -0.5 * _table[at + 8], _length[index], _table[at + 8])
	if part == Part.STREAK:
		return Rect2(0.0, -0.5 * _table[at], _length[index], _table[at])
	var tall: float = _table[at + 5]
	return Rect2(-CORE_AHEAD * _table[at + 4], -0.5 * tall, _table[at + 4], tall)


## Paints the plan into `item`, the FxUber item with its material on, from the page `page` over
## the UV cell `uv` (`FxPage.uv_region`): per shell the glow, the streak, then the core over it.
## Leaves the item's transform at identity. Allocates nothing.
func paint(item: CanvasItem, page: Texture2D, uv: Rect2) -> void:
	_drawn = 0
	for index: int in _count:
		for part: int in PARTS:
			if not part_drawn(index, part):
				continue
			item.draw_set_transform(_head[index], _back[index])
			item.draw_texture_rect_region(page, part_rect(index, part), uv, part_code(index, part))
			_drawn += 1
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The reduced effects' paint, with no material: per shell a plain line for the streak (orange,
## the class's alpha) and one for the core (white-yellow), butt caps, from the shell's place back.
## Leaves the item's transform at identity. Allocates nothing.
func paint_plain(item: CanvasItem) -> void:
	_drawn = 0
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for index: int in _count:
		var back: Vector2 = Vector2.from_angle(_back[index])
		var at: int = _weapon[index] * STRIDE
		var place: Vector2 = _head[index]
		if part_drawn(index, Part.STREAK):
			var tail: Color = Color(_ramp_streak, _table[at + 1])
			item.draw_line(place, place + back * _length[index], tail, _table[at])
			_drawn += 1
		if part_drawn(index, Part.CORE):
			var ahead: Vector2 = place - back * (CORE_AHEAD * _table[at + 4])
			var core: Color = Color(_ramp_core, _table[at + 6])
			item.draw_line(ahead, ahead + back * _table[at + 4], core, _table[at + 5])
			_drawn += 1
