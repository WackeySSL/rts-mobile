class_name EffectsLayer
extends Node2D
## Combat effects over the runner's published snapshot (assets/art/STYLE.md "Combat effects"): a
## tracer and a muzzle flash for a shot, a puff where a shell lands, a burst where a vehicle dies
## and a fade where infantry does. It reads `runner.snapshot.events` inside `runner.ticked`
## (ADR 0012 section 3). The runner emits `ticked` once per tick, right after it publishes that
## tick's snapshot, also when a frame plays several catch-up ticks, so every tick's events are read
## once and none twice.
##
## The effects live in a fixed ring of `capacity` slots in packed arrays (ADR 0011 section 3): the
## newest overwrites the oldest and an effect costs no object. An effect lives its lifetime on
## `clock`, match time in ms (`LifeClock`, P752): it is born at its tick's time
## (`LifeClock.tick_ms`) and ages with the match, so a pause or the app in the background freezes it
## and the same tick and alpha give the same plan on every device. A puff's and a burst's lifetimes
## are `life.impact_life_ms` and `life.blast_life_ms`, the others LIFETIME_MS's. Each effect keeps a
## look, `LifeClock.mix` of its event's id, tick and kind, for the variants of the flipbooks (P765);
## today's art has one variant of each kind. It is drawn at the event's own positions, which a SHOT
## carries for both units, so a tracer shows after either is gone. Shots and impacts are not
## filtered by owner (an armed neutral, owner 0, shoots like anyone); only the fog filter below
## exempts an own unit's death.
##
## The fog hides an effect as it is born (ADR 0010 section 2), by the tile of the point it is at
## (`snapshot.cell_of`) in that tick's fog: an effect on a tile the local player does not see is
## never added, so a fight in the dark takes no slot of the ring either. A SHOT shows its muzzle
## flash when the shooter's tile is seen and its tracer when either end is, the death of an own unit
## always shows (its sight ends with it, so its own tile can be dark in that very tick), and
## `reveal_enemies` adds everything (the perf arena, and tests whose subject is not fog).
##
## The fog layer lies on the ground at z 4, under this layer (ADR 0023 section 2), so it does not
## cover what a tracer draws over a tile the player does not see: a tracer with both ends seen is
## drawn whole, one with a single end seen is clipped at birth to the seen tiles (ADR 0022 section
## 4, kept by ADR 0023): it runs from the seen end and stops at the last point of a
## TRACER_STEP_MILLI step whose tile the local player sees in that tick's fog, and the slot keeps
## the clipped end; `_draw` does not change.
##
## Every effect is placed by `IsoProjection` (ADR 0023 section 1) and lifted by `SpriteLift`: a
## flash and a tracer by the muzzle height of the shot's weapon (a shell flies level, so a tracer's
## two ends stand at that height), a puff and a burst on the ground point, a fade at the middle of
## the frame of the unit that died. The heights are the sheets' (`world_sort`; without one, the
## defaults of `SpriteLift`). On relief every point is lifted by its own ground lift too
## (`WorldSort.relief`, ADR 0055 section 9): a tracer from a plateau to the low ground slopes
## (P687b).
##
## `_process` plans the frame's lines and quads into reused packed arrays and `_draw` paints that
## plan: tracers as straight lines (butt caps: draw_line has no round ones, which STYLE.md asks
## for), everything else as quads of one atlas (ADR 0011 section 3, z 50 in ADR 0023 section 2).
##
## A bomber's hitscan SHOT drops a falling bomb instead of a tracer (P887, `BombFall`): the baked
## bomb body falls to the target over `bomb_fall_ms`, drawn after the quads; the flash stays.
##
## A shell that overflowed the slot pool (P42b) has a SHOT and no IMPACT: it gets the flash and no
## puff, and its damage shows in the health bar. The shipped data keeps that count at 0.

## P888's MUZZLE and IMPACT_FLASH (the FLASH sprite stays for a claim and for reduced effects) and
## P887's BOMB (the falling bomb body).
enum Kind { FLASH, TRACER, PUFF, BURST, FADE, MUZZLE, IMPACT_FLASH, BOMB }

const DEFAULT_LIFE: LifeSettings = preload("res://data/life_settings.tres")
## Regions of the effects atlas in px of the imported texture (STYLE.md); a quad is square, drawn at
## the centre of its region. `FxPage` packs them; the layer draws the page's copies.
const BURST: Rect2 = Rect2(0, 0, 80, 80)
const PUFF: Rect2 = Rect2(84, 0, 56, 56)
## The flash of a claimed vehicle changing hands (P727b), px.
const CLAIM_FLASH_PX: float = 48.0
const FLASH: Rect2 = Rect2(144, 0, 32, 32)
const REGIONS: Array[Rect2] = [BURST, PUFF, FLASH]  ## Indexed by REGION_*.
const REGION_BURST: int = 0
const REGION_PUFF: int = 1
const REGION_FLASH: int = 2
## The flipbook quads (P765): a burst is the `explosion_smoke` strip and a shell's puff the `dust`
## strip of the page, one cell chosen by the effect's age (the rule of `FxRing`'s once-over-the-life
## animation: `floor(age / life * FRAMES)`, clamped). They come after the flat regions in
## `_quad_region`; `REGIONS` stays the flat three.
const REGION_SMOKE: int = 3
const REGION_DUST: int = 4
const FLIPBOOKS: Array[StringName] = [&"explosion_smoke", &"dust"]  ## Indexed by REGION_SMOKE - 3.
## A flipbook's fill: the late frames' visible width as a share of the cell (P765 round 2), measured
## from the strips in assets/art/fx/ as the mean width of the opaque extent (alpha above 32, 8 of
## 255) of frames 12 to 15 (explosion_smoke 0.698, 0.719, 0.740, 0.781; dust 0.573, 0.583, 0.594,
## 0.615). A quad is drawn 1 / fill times its target width, so the smoke or dust ends as wide as
## the target. Indexed like FLIPBOOKS; `tests/view/test_effects_layer_smoke.gd` re-measures them.
const SMOKE_FILL: float = FxRegions.FILL[&"explosion_smoke"]
const DUST_FILL: float = FxRegions.FILL[&"dust"]
const FLIPBOOK_FILL: Array[float] = [SMOKE_FILL, DUST_FILL]
## The names of `REGIONS` on the effects page (`FxPage.effects_key`), indexed by REGION_*: FxPage
## packs them under these names and the layer reads them back by the same.
const PAGE_KEYS: Array[StringName] = [&"burst", &"puff", &"flash"]
const KINDS: int = 8  ## Kind's size: the stride of a look's salt.

## STYLE.md times in ms of match time: the lifetime of each Kind (0: read from `life`).
const LIFETIME_MS: PackedInt32Array = [100, 120, 0, 0, 700, 0, 0, 0]
## The coded quads (shader modes) one ring slot adds: a flash's halo and its core.
const CODED_PER_SLOT: int = 2
const FLASH_FULL_MS: int = 40  ## Alpha 1 up to here, then linear to 0 at the lifetime.
## A shell's dust and a burst's smoke do not grow here: their flipbooks swell by themselves (P765).
## They hold full alpha for `hold_ms` and then fade linearly to the end of their life.
const BURST_PX: float = 80.0  ## Target widths in world px: a vehicle's burst and an infantry fade.
const FADE_PX: float = 24.0
const FADE_ALPHA: float = 0.7  ## Linear to 0 over the whole lifetime.
## Colour pass; the outline pass (not a fighter's plain tracer, P886) is OUTLINE_DP wider.
const TRACER_DP: float = 1.5
## What a weapon id that the tables below lack gets.
const FLASH_DEFAULT_PX: float = 24.0
const PUFF_DEFAULT_PX: float = 80.0
const GEO_STRIDE: int = 5  ## A slot's x, y, end x, end y and size, in world px.
const TRACER_STEP_MILLI: int = 250  ## A quarter tile: how far a clipped tracer is probed at a time.
## A blast's burst (a rupture's, P112b, a mine's and a splash's) is a smoke quad whose late frames
## are as wide as the damage circle on the ground; its base anchor stands on the ground point.

## Ring slots; the setter makes a new, empty ring. 320 since P765 (the flipbook lifetimes, a burst
## lives 2600 ms, make perf_bases, perf_air and perf_arena overwrite live effects below it), 416
## since P888 and P887: an impact's flash and a falling bomb are slots of their own (at 384
## perf_air still overwrote 2 live effects; at 416 none). Since P894 a burst lives 1400 ms and
## an impact 500 ms, so 416 has headroom.
@export var capacity: int = 416:
	set(value):
		capacity = maxi(value, 1)
		_make_ring()
@export var runner: MatchRunner
## The sorted world, whose sheets say how high a muzzle and the middle of a frame stand. Without
## one the heights are the defaults of `SpriteLift`.
@export var world_sort: WorldSort
## A puff's and a burst's lifetimes and holds (`impact_life_ms`, `blast_life_ms`, `impact_hold_ms`,
## `blast_hold_ms`) and `reduced`, for the
## uber material (ADR 0059); unset: the data file.
@export var life: LifeSettings
## Adds the effects on tiles the fog hides too: the perf arena, and tests that are not about fog.
@export var reveal_enemies: bool = false
## Where the crater of a landed rupture goes (P112b); null: the burst only.
@export var decals: DecalLayer
## The projectile layer whose missile exhausts (P883) this layer paints into its FxUber item; null:
## none are drawn.
@export var projectiles: ProjectileLayer
## The unit layer, for a turret's mount on its hull's frame (`Muzzle`); null: the east frame's.
@export var unit_layer: UnitLayer
## The look: palette colours, exports of this world-space layer like the other view layers'.
@export var tracer_color: Color = Color("FFD84D")
@export var edge_color: Color = FeedbackStyle.OUTLINE
## Per weapon id (`weapon_ids[i]`): the flash quad's side and the impact puff's side, in world px.
## The muzzle point is `Muzzle.point` (P896), from `LifeSettings.muzzle_barrel`, not a table here.
## Every weapon a shipped `data/units` file fires has a row, a hitscan one no puff (it lands no
## IMPACT) (P117d).
## The Phase 3 faction weapons take the row of the old weapon of the same kind of shooter, as
## `SpriteLift.MUZZLE_PX` does: `breaker_rocket` the rocket's, `redoubt_gun` the turret's and
## `arcline_gun` the artillery's, `facet_rifle` (ECO2a) the rifle's.
@export var flash_px: Dictionary[StringName, float] = {
	&"tank_cannon": 32.0,
	&"rocket": 24.0,
	&"rifle": 16.0,
	&"facet_rifle": 16.0,
	&"hoist_crew_gun": 16.0,
	&"kite_crew_gun": 16.0,
	&"heavy_cannon": 24.0,
	&"turret_gun": 24.0,
	&"artillery_gun": 24.0,
	&"breaker_rocket": 24.0,
	&"redoubt_gun": 24.0,
	&"arcline_gun": 24.0,
	&"burst_stack_gun": 24.0,
	&"sky_needle_gun": 24.0,
	&"torchjet_gun": 24.0,
	&"glint_gun": 24.0,
	&"drillhead_bombs": 24.0,
	&"sunfall_bombs": 24.0,
}
@export var puff_px: Dictionary[StringName, float] = {
	&"tank_cannon": 80.0,
	&"rocket": 112.0,
	&"heavy_cannon": 80.0,
	&"turret_gun": 80.0,
	&"artillery_gun": 80.0,
	&"breaker_rocket": 112.0,
	&"redoubt_gun": 80.0,
	&"arcline_gun": 80.0,
	&"burst_stack_gun": 80.0,
	&"sky_needle_gun": 80.0,
}

var slots_read: int = 0  ## The slots the plans read so far (a test hook).
## Match time in ms that effects age and expire by (`_match_ms`, set in `_init`). Tests replace it.
var clock: Callable
## The frame's flash quads in shader modes (P888), painted by `_paint_coded`; public for the tests.
var flashes: FlashPlan = FlashPlan.new()
## A squad run over (CRUSHED, row 255): its own ring and quads, a child drawn over this layer's,
## made in `_ready` (a layer freed outside the tree leaves no orphan).
var crush: CrushFx

## The effects page the quads are drawn from (`FxPage`) and where each of `REGIONS` is on it.
var _page: FxPage = FxPage.shared()
var _page_regions: Array[Rect2] = _page.effects_regions(PAGE_KEYS)
## The anchor of a flipbook cell as a share of its side (`FxRegions.anchor`), per FLIPBOOKS entry.
var _anchor_share: PackedVector2Array = PackedVector2Array()
## Each FLIPBOOKS strip on the page (empty: left out, `_add_flipbook` plans no quad for it).
var _strips: Array[Rect2] = []
var _fx: FxUber = null  ## The uber material's item (ADR 0059; P773 draws the fireballs in it).
var _bombs: BombFall = BombFall.new(_page)  ## The falling bombs' frames, turns and plan (P887).
var _serial: int = -1  ## match_serial the ring holds effects of.
var _dp_px: float = 1.0  ## Base px per dp, read when the window changes.
var _size: int = 0  ## Slots in the ring (capacity when it was made).
var _head: int = 0  ## The slot the next effect takes.
var _count: int = 0  ## Slots in use, up to _size: the oldest is at _head - _count.
var _live_until: int = 0  ## Clock ms after which no effect of the ring is alive.
var _landings: StrikeLandings = StrikeLandings.new()  ## Finds the ruptures that land (P112b).
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedInt64Array = PackedInt64Array()
var _look: PackedInt32Array = PackedInt32Array()  ## Per slot, `LifeClock.mix` of its event.
## Per slot, 1 for an effect that starts later than its tick (a bomb's target, P887): it is not
## drawn before its birth. Any other effect's age clamps at 0, as before.
var _later: PackedByteArray = PackedByteArray()
var _look_id: int = 0  ## The id and the salt `_push` mixes into a new slot's look.
var _look_salt: int = 0
var _geo: PackedFloat32Array = PackedFloat32Array()
## The frame's plan. Line `i` has x, y, end x and end y at 4i; a tracer is two lines, the
## outline pass and then the colour pass (a plain one, P886: the colour pass only). Quad `i` has
## its dst rect at 4i and its region.
var _line_points: PackedFloat32Array = PackedFloat32Array()
var _line_width: PackedFloat32Array = PackedFloat32Array()
var _line_color: PackedColorArray = PackedColorArray()
var _quad_rect: PackedFloat32Array = PackedFloat32Array()
var _quad_region: PackedInt32Array = PackedInt32Array()
var _quad_frame: PackedInt32Array = PackedInt32Array()  ## A flipbook quad's cell, else 0.
var _quad_alpha: PackedFloat32Array = PackedFloat32Array()
var _quad_look: PackedInt32Array = PackedInt32Array()
var _uv: Rect2 = _page.uv_region()  ## The page's UV cell the coded quads draw.
var _lines: int = 0
var _quads: int = 0
var _drawn_lines: int = 0
var _drawn_quads: int = 0


func _init() -> void:
	clock = _match_ms
	for kind: StringName in FLIPBOOKS:
		_anchor_share.append(FxRegions.anchor(kind) / float(FxRegions.CELL))
		_strips.append(_page.region(FxPage.strip_key(kind)))
	_make_ring()


func _ready() -> void:
	if life == null:
		life = DEFAULT_LIFE
	_bombs.refresh(life)
	_fx = FxUber.attach(self)
	_fx.painter = _paint_coded
	get_viewport().size_changed.connect(_read_dp)
	_read_dp()
	if runner != null:
		runner.ticked.connect(_on_ticked)
	crush = CrushFx.new()
	crush.layer = self
	add_child(crush)


func _process(_delta: float) -> void:
	var had_plan: bool = _lines > 0 or _quads > 0 or _bombs.count() > 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap != null:
		_follow_match(snap)
		_fx.follow(LifeClock.ms(snap, runner.alpha()), life.reduced, life)  # The data's ramp.
	_plan()
	if decals != null:
		decals.follow_marks(int(clock.call()))  # The scorches' and bomb craters' fade (P753).
	if had_plan or _lines > 0 or _quads > 0 or _bombs.count() > 0:
		queue_redraw()
	# ProjectileLayer is processed before this layer (its node comes first in main.tscn and
	# perf_arena.tscn), so the exhaust painted below is this frame's plan, not the last one.
	var exhaust: bool = (
		projectiles != null
		and (
			projectiles.exhaust_count() > 0
			or projectiles.drawn_exhaust() > 0
			or projectiles.shells.count() > 0
			or projectiles.shells.drawn() > 0
		)
	)
	if exhaust or flashes.count() > 0 or flashes.drawn() > 0:
		_fx.queue_redraw()  # Exhausts (P883), shell streaks (P886), flashes (P888), the clearing.


## Paints the shader's quads into the FxUber item: the missiles' exhaust (P883), the shells'
## streaks (P886), then the flashes (P888). Reduced effects have no material: the projectile layer
## draws a shell's plain lines itself.
func _paint_coded(item: CanvasItem) -> void:
	if life.reduced:
		if projectiles != null:
			projectiles.exhaust().skip()
		flashes.skip()
		return
	if projectiles != null:
		projectiles.paint_exhaust(item)
	flashes.paint(item, _page.texture(), _uv)


## The falling bombs' plan (P887): `count`, and per quad `position`, `turn`, `frame` and `size`.
func bombs() -> BombFall:
	return _bombs


## The kind (`Kind`) of the newest effect, -1 for none; for the tests.
func newest_kind() -> int:
	return -1 if _count == 0 else _kind[(_head - 1 + _size) % _size]


## Effects alive now by `clock`: the ones whose lifetime has not run out.
func active_count() -> int:
	var now: int = int(clock.call())
	if now >= _live_until:
		return 0
	var alive: int = 0
	for step: int in _count:
		var slot: int = (_head - _count + _size + step) % _size
		if now - _born[slot] < lifetime_ms(_kind[slot]):
			alive += 1
	return alive


func line_count() -> int:
	return _lines


func quad_count() -> int:
	return _quads


func drawn_lines() -> int:
	return _drawn_lines


func drawn_quads() -> int:
	return _drawn_quads


## Line `index` of the plan: its ends and width in world px, and its colour with the alpha.
func line_from(index: int) -> Vector2:
	return Vector2(_line_points[index * 4], _line_points[index * 4 + 1])


func line_to(index: int) -> Vector2:
	return Vector2(_line_points[index * 4 + 2], _line_points[index * 4 + 3])


func line_width(index: int) -> float:
	return _line_width[index]


func line_color(index: int) -> Color:
	return _line_color[index]


## Quad `index` of the plan: where it is drawn in world px, the region it shows (BURST, PUFF or
## FLASH of the effects atlas, or for a flipbook quad its cell on the page, `FxPage.frame_region`)
## and its alpha.
func quad_rect(index: int) -> Rect2:
	var at: int = index * 4
	return Rect2(_quad_rect[at], _quad_rect[at + 1], _quad_rect[at + 2], _quad_rect[at + 3])


func quad_region(index: int) -> Rect2:
	var region: int = _quad_region[index]
	if region >= REGION_SMOKE:
		return _page.frame_region(FLIPBOOKS[region - REGION_SMOKE], _quad_frame[index])
	return REGIONS[region]


## Flipbook `kind` ("explosion_smoke" or "dust") of quad `index`, or an empty name for a flat quad.
func quad_flipbook(index: int) -> StringName:
	var region: int = _quad_region[index]
	return FLIPBOOKS[region - REGION_SMOKE] if region >= REGION_SMOKE else &""


## The cell of flipbook quad `index`, 0 for a flat quad.
func quad_frame(index: int) -> int:
	return _quad_frame[index]


func quad_alpha(index: int) -> float:
	return _quad_alpha[index]


## The look of quad `index`'s effect: `LifeClock.mix` of its event's id, tick and kind.
func quad_look(index: int) -> int:
	return _quad_look[index]


## The lifetime of Kind `kind` in ms of match time: a puff's and a burst's from `life` (the data
## file when unset), the others LIFETIME_MS's.
func lifetime_ms(kind: int) -> int:
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	if kind == Kind.PUFF:
		return settings.impact_life_ms
	if kind == Kind.BURST:
		return settings.blast_life_ms
	if kind == Kind.MUZZLE:
		return settings.muzzle_life_ms
	if kind == Kind.IMPACT_FLASH:
		return settings.impact_flash_life_ms
	if kind == Kind.BOMB:
		return maxi(settings.bomb_fall_ms, 1)
	return LIFETIME_MS[kind]


## How long Kind `kind` stays at full alpha before it fades, ms of match time.
func hold_ms(kind: int) -> int:
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	match kind:
		Kind.PUFF:
			return settings.impact_hold_ms
		Kind.MUZZLE:
			return settings.muzzle_hold_ms
		Kind.IMPACT_FLASH:
			return settings.impact_flash_hold_ms
	return settings.blast_hold_ms


## Match time now, in whole ms: the runner's published tick and alpha; 0 before a snapshot.
func _match_ms() -> int:
	if runner == null or runner.snapshot == null:
		return 0
	return int(LifeClock.ms(runner.snapshot, runner.alpha()))


## The look numbers: `life`, the data file when unset.
func _life() -> LifeSettings:
	return life if life != null else DEFAULT_LIFE


## 1 until `full_ms`, then linear to 0 at `end_ms`.
static func hold_then_fade(age_ms: int, full_ms: int, end_ms: int) -> float:
	if age_ms <= full_ms:
		return 1.0
	return clampf(float(end_ms - age_ms) / float(end_ms - full_ms), 0.0, 1.0)


func _make_ring() -> void:
	_size = capacity
	_kind.resize(_size)
	_born.resize(_size)
	_look.resize(_size)
	_later.resize(_size)
	_geo.resize(_size * GEO_STRIDE)
	_line_points.resize(_size * 8)  # Two lines of four numbers for each slot.
	_line_width.resize(_size * 2)
	_line_color.resize(_size * 2)
	_quad_rect.resize(_size * 4)
	_quad_region.resize(_size)
	_quad_frame.resize(_size)
	_quad_alpha.resize(_size)
	_quad_look.resize(_size)
	flashes.ensure(_size * CODED_PER_SLOT)
	_bombs.resize(_size)
	_empty()


## No effect and no plan, as at the start of a match.
func _empty() -> void:
	_head = 0
	_count = 0
	_live_until = 0
	_lines = 0
	_quads = 0
	flashes.begin()
	_bombs.begin()


func _read_dp() -> void:  # dp changes with the window.
	_dp_px = UiScale.base_px_per_dp()


## Empties the ring when `snap` is of another match than the one it holds.
func _follow_match(snap: MatchSnapshot) -> void:
	if snap.match_serial != _serial:
		_serial = snap.match_serial
		_empty()


## One tick's events: a SHOT, an IMPACT or a DIED each add effects at the positions they carry.
## They are born at the tick's match time, so a frame's earlier ticks start older by their ticks.
func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap == null:
		return
	_follow_match(snap)
	var events: PackedInt32Array = snap.events
	var now: int = int(LifeClock.tick_ms(snap.tick))
	_look_salt = snap.tick
	if unit_layer != null:  # Its rows follow this snapshot: a unit gone or new in this tick.
		unit_layer.sync_rows()
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		var kind: int = events[at]
		_look_id = events[at + 1]  # The shooter, the shell, the unit or the mine.
		if kind == World.Event.SHOT:
			_add_shot(snap, at, now)
		elif kind == World.Event.IMPACT:
			_add_impact(snap, at, now)
		elif kind == World.Event.DIED and not CrushFx.crushed(events, _look_id):
			_add_death(snap, at, now)
		elif kind == World.Event.MINE_BLAST:
			_add_mine_blast(snap, at, now)
		elif kind == World.Event.CLAIMED:
			_add_claim(snap, at, now)
	_add_ruptures(snap, now)


## A rupture that landed in this tick (`StrikeLandings`, ADR 0023 section 10) bursts at its point
## and leaves its crater in `decals`, its ground circle at the rupture's radius
## (`CraterRegions.draw_scale`; the 3 tiles of the shipped Deep Bore are twice the sheet's 1.5). It
## does both where the local player saw the point's tile as it hit: in the fog of the last tick the
## rupture was in the air (`StrikeLandings.was_seen`, which the landing step's own kills cannot take
## away) or in this tick's. That is the rule of the craters of `BuildingLayer`, which tests the fog
## from before the deaths (a landing in the dark draws nothing, and a crater stays for the match).
## The burst is a BURST of a ring slot, so a rupture takes no object.
func _add_ruptures(snap: MatchSnapshot, now: int) -> void:
	var viewer: int = 0 if reveal_enemies else FogLayer.local_player_of(runner)
	var landed: int = _landings.update(snap, viewer)
	var radius: int = StrikeLandings.rupture_radius(snap) if landed > 0 else 0
	if radius <= 0:
		return  # Nothing landed, or a roster with no rupture to give it a size.
	# The whole damage circle, as the mine's (Michael, 2026-11-30): ellipse_px is the half-width.
	var side: float = 2.0 * IsoProjection.ellipse_px(radius).x
	for index: int in landed:
		var at: Vector2i = _landings.point(index)
		if not (_landings.was_seen(index) or _seen(snap, at.x, at.y)):
			continue
		var relief: int = _relief_px(at.x, at.y)
		var ground: Vector2 = IsoProjection.ground_to_px(at.x, at.y) - Vector2(0.0, relief)
		_look_id = at.x * 31 + at.y  # A rupture has no id here: its landing point.
		_push(Kind.BURST, now, ground, Vector2.ZERO, side)
		if decals != null:
			decals.add_crater(ground, radius, relief, world_sort, _look_id)


## `[MINE_BLAST, mine id, x, y, weapon, owner, 0, 0]` (P293): a burst as wide as the circle of the
## weapon's `blast_milli` at the cell, where the local player sees it or lost a unit to it (its
## sight went with the unit in the same tick), as a rupture's (ADR 0037 section 8).
## The scorch it leaves is `MineLayer`'s. A weapon with no blast radius bursts nowhere.
func _add_mine_blast(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	var weapon: int = events[at + 4]
	var blast: PackedInt32Array = snap.weapon_blast_milli
	var radius: int = blast[weapon] if weapon >= 0 and weapon < blast.size() else 0
	if radius < 1:
		return
	var player: int = FogLayer.local_player_of(runner)
	var died: bool = MineLayer.own_unit_died_in(
		snap, events[at + 2], events[at + 3], radius, player
	)
	if not (died or _seen(snap, events[at + 2], events[at + 3])):
		return
	# The whole damage circle, as a splash burst (Michael, 2026-11-30): ellipse_px is the half-width.
	var side: float = 2.0 * IsoProjection.ellipse_px(radius).x
	var ground: Vector2 = (
		IsoProjection.ground_to_px(events[at + 2], events[at + 3])
		- Vector2(0.0, _relief_px(events[at + 2], events[at + 3]))
	)
	_push(Kind.BURST, now, ground, Vector2.ZERO, side)


## Whether the point (x, y), in milli-tiles, is on a tile that the fog does not hide from the
## local player in `snap`.
func _seen(snap: MatchSnapshot, x: int, y: int) -> bool:
	return reveal_enemies or FogLayer.is_seen(snap, FogLayer.local_player_of(runner), x, y)


## [SHOT, shooter id, shooter x, shooter y, target id, weapon, target x, target y]: a flash at
## the muzzle, the barrel's tip (`Muzzle.point`, P896: the turret's pivot, the type's barrel length
## in ground tiles along the shot's bearing, lifted by the barrel's rise), and for a hitscan weapon
## a tracer from there to the target's position, lifted to the weapon's muzzle height. The ends
## are the event's, not the rows'. The flash needs the shooter's tile seen, the tracer either
## end's: a
## tracer with one end seen is clipped to the seen tiles (`_last_seen_point`). A bomber's weapon
## (a row in `LifeSettings.bomb_kind`) drops a bomb instead of the tracer (`BombFall`, P887), where
## the target's tile is seen.
func _add_shot(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	var shooter_at: Vector2 = Vector2(events[at + 2], events[at + 3])  # Milli-tiles.
	var target_at: Vector2 = Vector2(events[at + 6], events[at + 7])
	var from_seen: bool = _seen(snap, events[at + 2], events[at + 3])
	var target_seen: bool = _seen(snap, events[at + 6], events[at + 7])
	if not (from_seen or target_seen):
		return
	var weapon: int = events[at + 5]
	var weapon_id: StringName = _weapon_id(snap, weapon)
	var lift: float = SpriteLift.muzzle_lift_px(snap.weapon_ids, weapon, _sheet_muzzle_px(weapon))
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	var row: int = snap.index_of(events[at + 1])
	var barrel: Vector2 = Muzzle.barrel(settings, Muzzle.art_id(world_sort, snap, row), lift)
	var shooter: Vector2 = _lifted(shooter_at, lift)
	var target: Vector2 = _lifted(target_at, lift)
	var muzzle: Vector2 = Muzzle.point(
		events[at + 2],
		events[at + 3],
		events[at + 6],
		events[at + 7],
		barrel,
		Muzzle.mount_of(world_sort, unit_layer, snap, row),
		float(_relief_px(events[at + 2], events[at + 3]))
	)
	var span: float = shooter.distance_to(target)
	var along: float = Muzzle.ground_share(
		events[at + 2], events[at + 3], events[at + 6], events[at + 7], barrel.x
	)  # The muzzle's share of the ground line, for a bomb's release and a clipped tracer.
	var speeds: PackedInt32Array = snap.weapon_projectile_speed
	var bomb: int = _bombs.kind_index(_life().bomb_kind.get(weapon_id, &""))
	if bomb >= 0:
		if target_seen:  # A bomb falls onto the target: its tile is the one the fog tests.
			_add_bomb(snap, at, now, bomb, along)
	elif weapon >= 0 and weapon < speeds.size() and speeds[weapon] == 0:
		var from: Vector2 = muzzle
		var to: Vector2 = target
		var muzzle_at: Vector2 = shooter_at.lerp(target_at, along)  # The muzzle's ground point.
		if not from_seen:  # Either end is seen, so the target is: the line starts from it.
			from = _lifted(_last_seen_point(snap, target_at, muzzle_at), lift)
		elif not target_seen:
			to = _lifted(_last_seen_point(snap, muzzle_at, target_at), lift)
		var plain: bool = _life().tracer_plain.has(weapon_id)  # The fighters': no outline pass.
		_push(Kind.TRACER, now, from, to, 1.0 if plain else 0.0)
	if from_seen:
		# The flash looks along the shot (the slot's end x holds the screen angle), P888.
		var heading: float = (target - muzzle).angle() if span > 0.0 else 0.0
		var side: float = flash_px.get(weapon_id, FLASH_DEFAULT_PX)
		var back: float = settings.muzzle_back_px.get(weapon_id, settings.muzzle_back_default_px)
		_push(Kind.MUZZLE, now, muzzle, Vector2(heading, back), side)


## A bomb of kind `bomb` (`BombFall.kind_index`) for the SHOT at `at`: it falls from under the
## shooter, `along` of the way to the target (the muzzle's share), to the target's ground point.
## The slot keeps both ground points (with their relief) and the release height (`BombFall`).
func _add_bomb(snap: MatchSnapshot, at: int, now: int, bomb: int, along: float) -> void:
	var events: PackedInt32Array = snap.events
	var shooter_at: Vector2 = Vector2(events[at + 2], events[at + 3])
	var target_at: Vector2 = Vector2(events[at + 6], events[at + 7])
	var release_at: Vector2 = shooter_at.lerp(target_at, along)
	var drop: float = BombFall.release_px(snap, world_sort, snap.index_of(events[at + 1]))
	var ground: Vector2 = _lifted(target_at, 0.0)
	_push(Kind.BOMB, now, _lifted(release_at, 0.0), ground, drop)
	_bombs.set_slot((_head - 1 + _size) % _size, bomb, release_at, target_at, _look_id)
	# At the landing (P753): the blast (the fireball and the smoke) on the target's ground point,
	# `impact_px` wide, and its crater; no row, no blast.
	var width: float = _life().impact_px.get(_weapon_id(snap, events[at + 5]), 0.0)
	if width > 0.0:
		var landing: int = now + BombFall.delay_ms(snap, events[at + 5], _life())
		_push(Kind.BURST, landing, ground, Vector2.ZERO, width)
		var slot: int = (_head - 1 + _size) % _size
		_later[slot] = int(landing > now)
		if decals != null:  # Its variant by the blast's look: each bomb of a bomber its own.
			var lift: int = _relief_px(events[at + 6], events[at + 7])
			decals.add_bomb_crater(ground, _look[slot], landing, _life(), lift, world_sort)


## The world px of the ground point `at` (milli-tiles, rounded to the milli) lifted `lift` px, and
## by the relief's lift there (ADR 0055 section 9, P687b; 0 on a map without relief).
func _lifted(at: Vector2, lift: float) -> Vector2:
	var x: int = roundi(at.x)
	var y: int = roundi(at.y)
	return IsoProjection.ground_to_px(x, y) - Vector2(0.0, lift + _relief_px(x, y))


## The relief's lift (px) of the ground point (`x`, `y`), 0 without a sorted world or relief.
func _relief_px(x: int, y: int) -> int:
	return world_sort.relief.lift_at(x, y) if world_sort != null else 0


## The last point on the ground line from `seen_end` towards `far_end` (milli-tiles) whose tile the
## local player sees, probed in TRACER_STEP_MILLI steps from the seen end (the far end itself
## last), at most one step more than the line holds; `seen_end` itself when the first step is
## already dark. No allocation.
func _last_seen_point(snap: MatchSnapshot, seen_end: Vector2, far_end: Vector2) -> Vector2:
	var span: float = seen_end.distance_to(far_end)
	if span <= 0.0:
		return seen_end
	var heading: Vector2 = (far_end - seen_end) / span
	var last: Vector2 = seen_end
	for step: int in range(1, int(span / TRACER_STEP_MILLI) + 2):
		var point: Vector2 = seen_end + heading * minf(float(step * TRACER_STEP_MILLI), span)
		if not _seen(snap, roundi(point.x), roundi(point.y)):
			break
		last = point
	return last


## [IMPACT, projectile id, x, y, target id or 0, weapon, owner, splash radius or 0]: a puff where
## the shell came down (the dust's base on the ground point), and for a splash radius
## above 0 a burst as wide as the damage circle (twice the radius) on the ground there (ADR 0064
## section 8; reduced effects keep it, like the mine burst).
func _add_impact(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	if not _seen(snap, events[at + 2], events[at + 3]):
		return
	var weapon_id: StringName = _weapon_id(snap, events[at + 5])
	# The dust rises from the ground point (with its relief), not from the height the shell flew at.
	var landing: Vector2 = _lifted(Vector2(events[at + 2], events[at + 3]), 0.0)
	var puff: float = puff_px.get(weapon_id, PUFF_DEFAULT_PX)
	_push(Kind.PUFF, now, landing, Vector2.ZERO, puff)
	var radius: int = events[at + 7]
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	# The shell's scorch (P753), under the puff's fog rule; none from flak or a hit on a flyer.
	if decals != null and DecalLayer.scorches_ground(snap, events[at + 4], events[at + 5]):
		var lift: int = _relief_px(events[at + 2], events[at + 3])
		decals.add_scorch(landing, now, settings, lift, world_sort)
	if not settings.reduced:  # The short bright flash over the dust (P888): the larger of the two.
		var side: float = puff
		if radius > 0:
			side = maxf(side, 2.0 * IsoProjection.ellipse_px(radius).x)
		_push(Kind.IMPACT_FLASH, now, landing, Vector2.ZERO, side * settings.impact_flash_scale)
	if radius > 0:
		# The whole circle: ellipse_px is the half-width and a quad's size is its full side.
		var side: float = 2.0 * IsoProjection.ellipse_px(radius).x
		var ground: Vector2 = (
			IsoProjection.ground_to_px(events[at + 2], events[at + 3])
			- Vector2(0.0, _relief_px(events[at + 2], events[at + 3]))
		)
		_push(Kind.BURST, now, ground, Vector2.ZERO, side)


## [DIED, unit id, x, y, type index, owner, DIED flag, 0]: a burst for a vehicle (any armour but
## infantry, a building too) and a fade for infantry. The fade is centred on the middle of the
## unit's frame; the burst's smoke rises from the unit's ground point.
func _add_death(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	match events[at + Removal.DIED_FLAG_AT]:
		Removal.FLAG_CANCELLED, Removal.FLAG_BOARDED, Removal.FLAG_CLAIMED:
			# A cancelled site plays nothing (ADR 0029 section 8, P165); nor does a boarding, nor a
			# claimed vehicle's removal (ADR 0056 section 8: its CLAIMED event flashes, P727b).
			return
		Removal.FLAG_EXTRACTED:
			_add_lift_out(snap, at, now)  # A captive lifted out at its pick-up (P727b).
			return
		Removal.FLAG_DEPLOYED:
			return  # An HQ vehicle became its Headquarters (ADR 0063 section 5; fold-out: P863).
		Removal.FLAG_SOLD:
			return  # A sale packs up (`BuildingCollapse`): no burst (ADR 0037 section 3).
	var own: bool = events[at + 5] == FogLayer.local_player_of(runner)
	if not (own or _seen(snap, events[at + 2], events[at + 3])):
		return
	var type: int = events[at + 4]
	if WorldSort.is_flyer(snap, type):
		return  # A flyer falls first and bursts where it lands (`AirLayer`).
	var armours: PackedInt32Array = snap.type_armour
	var infantry: bool = (
		type >= 0 and type < armours.size() and armours[type] == World.Armour.INFANTRY
	)
	var sheet: IsoSheetDef = null
	if world_sort != null and type >= 0 and type < snap.type_ids.size():
		sheet = world_sort.sheet(snap.type_ids[type])
	var lift: float = SpriteLift.centre_lift_px(
		sheet, World.Armour.INFANTRY if infantry else World.Armour.LIGHT
	)
	var at_ground: Vector2 = Vector2(events[at + 2], events[at + 3])
	var delay: int = _bombed_ms(snap, events[at + 1])  # A bomb's target: at its landing.
	if infantry:
		_push(Kind.FADE, now + delay, _lifted(at_ground, lift), Vector2.ZERO, FADE_PX)
	else:
		_push(Kind.BURST, now + delay, _lifted(at_ground, 0.0), Vector2.ZERO, BURST_PX)
	_later[(_head - 1 + _size) % _size] = int(delay > 0)


## How long after this tick the bomb that killed unit `id` lands (`BombFall.delay_ms`): the delay of
## the first SHOT of this tick's events aimed at it by a weapon that drops a bomb, 0 for none.
func _bombed_ms(snap: MatchSnapshot, id: int) -> int:
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.SHOT and events[at + 4] == id:
			var delay: int = BombFall.delay_ms(snap, events[at + 5], _life())
			if delay > 0:
				return delay
	return 0


## [DIED, id, x, y, type, owner, 4, 0], a captive lifted out at its pick-up (ADR 0056 section 6):
## no burst, the soft fade of a squad leaving, where the player sees it or for the player's own.
func _add_lift_out(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	var own: bool = events[at + 5] == FogLayer.local_player_of(runner)
	if not (own or _seen(snap, events[at + 2], events[at + 3])):
		return
	var at_ground: Vector2 = Vector2(events[at + 2], events[at + 3])
	_push(Kind.FADE, now, _lifted(at_ground, FADE_PX * 0.5), Vector2.ZERO, FADE_PX)


## [CLAIMED, id, x, y, type, new owner, 0, 0], a claimed vehicle back for its new owner (ADR 0056
## section 8, P724c): one flash on its ground point where the player sees it. No sound: no cue of
## the table fits a change of hands, so it stays silent.
func _add_claim(snap: MatchSnapshot, at: int, now: int) -> void:
	var events: PackedInt32Array = snap.events
	if not _seen(snap, events[at + 2], events[at + 3]):
		return
	var at_ground: Vector2 = Vector2(events[at + 2], events[at + 3])
	_push(Kind.FLASH, now, _lifted(at_ground, 0.0), Vector2.ZERO, CLAIM_FLASH_PX)


## The sheets' muzzle height of weapon index `weapon`, 0 without a sorted world or a sheet.
func _sheet_muzzle_px(weapon: int) -> float:
	return world_sort.muzzle_px(weapon) if world_sort != null else 0.0


## The id of weapon index `weapon`, or an empty name for one the snapshot has no table row for.
static func _weapon_id(snap: MatchSnapshot, weapon: int) -> StringName:
	if weapon >= 0 and weapon < snap.weapon_ids.size():
		return snap.weapon_ids[weapon]
	return &""


## A vehicle's burst at world px `place` now: the landing of a falling flyer (`AirLayer`).
func burst_at(place: Vector2) -> void:
	var now: int = int(clock.call())
	_look_id = 0
	_look_salt = now
	_push(Kind.BURST, now, place, Vector2.ZERO, BURST_PX)


## Takes the next slot of the ring, the oldest once it is full.
func _push(kind: int, now: int, from: Vector2, to: Vector2, size: float) -> void:
	var slot: int = _head
	_head = slot + 1 if slot + 1 < _size else 0
	_count = mini(_count + 1, _size)
	_kind[slot] = kind
	_born[slot] = now
	_later[slot] = 0
	_look[slot] = LifeClock.mix(_look_id, _look_salt * KINDS + kind)
	var at: int = slot * GEO_STRIDE
	_geo[at] = from.x
	_geo[at + 1] = from.y
	_geo[at + 2] = to.x
	_geo[at + 3] = to.y
	_geo[at + 4] = size
	_live_until = maxi(_live_until, now + lifetime_ms(kind))


## Plans the lines and the quads of the frame from the ring, oldest effect first so a newer one
## is painted over an older one. Allocates nothing: the plan arrays are sized by the ring. The
## effects at the old end that lived out leave the ring first, so it reads few that are over.
func _plan() -> void:
	_lines = 0
	_quads = 0
	flashes.begin()
	_bombs.begin()
	if _count == 0:
		return
	var now: int = int(clock.call())
	if now >= _live_until:
		_empty()  # Nothing is left alive; later frames skip the scan.
		return
	var unit: float = _dp_px / get_canvas_transform().get_scale().x  # World px per dp.
	var slot: int = _head - _count
	if slot < 0:
		slot += _size
	while _count > 0 and now - _born[slot] >= lifetime_ms(_kind[slot]):
		_count -= 1
		slot = slot + 1 if slot + 1 < _size else 0
	slots_read += _count
	for _step: int in _count:
		var kind: int = _kind[slot]
		var age: int = maxi(now - _born[slot], 0)
		# A bomb's target starts at the landing (P887): not drawn before it.
		var started: bool = now >= _born[slot] or _later[slot] == 0
		if started and age < lifetime_ms(kind):
			_plan_effect(slot, kind, age, unit)
		slot += 1
		if slot == _size:
			slot = 0


## Adds the lines or the quad of the effect in `slot`, `age` ms old, to the plan.
func _plan_effect(slot: int, kind: int, age: int, unit: float) -> void:
	_quad_look[_quads] = _look[slot]  # A slot adds one quad at most; a tracer's lines leave it.
	var at: int = slot * GEO_STRIDE
	var x: float = _geo[at]
	var y: float = _geo[at + 1]
	var size: float = _geo[at + 4]
	if kind == Kind.TRACER:
		var fade: float = 1.0 - float(age) / float(lifetime_ms(Kind.TRACER))
		var end_x: float = _geo[at + 2]
		var end_y: float = _geo[at + 3]
		if size > 0.0:  # A plain tracer (P886): one bright line, a little whiter, no outline pass.
			var hot: Color = tracer_color.lerp(Color.WHITE, _life().tracer_plain_white)
			_add_line(x, y, end_x, end_y, TRACER_DP * unit, Color(hot, fade))
		else:
			var outline: float = (TRACER_DP + FeedbackStyle.OUTLINE_DP) * unit
			_add_line(x, y, end_x, end_y, outline, Color(edge_color, fade * fade))
			_add_line(x, y, end_x, end_y, TRACER_DP * unit, Color(tracer_color, fade))
	elif kind == Kind.FLASH:
		var alpha: float = hold_then_fade(age, FLASH_FULL_MS, lifetime_ms(Kind.FLASH))
		_add_quad(REGION_FLASH, x, y, size, alpha)
	elif kind == Kind.MUZZLE:
		_plan_muzzle(slot, age, size)
	elif kind == Kind.IMPACT_FLASH:
		_plan_impact_flash(slot, age, size)
	elif kind == Kind.PUFF:
		var life_ms: int = lifetime_ms(Kind.PUFF)
		var alpha: float = hold_then_fade(age, hold_ms(Kind.PUFF), life_ms)
		_add_flipbook(REGION_DUST, flipbook_frame(age, life_ms), x, y, size, alpha)
	elif kind == Kind.BURST:
		var life_ms: int = lifetime_ms(Kind.BURST)
		var alpha: float = hold_then_fade(age, hold_ms(Kind.BURST), life_ms)
		_add_flipbook(REGION_SMOKE, flipbook_frame(age, life_ms), x, y, size, alpha)
		if not _life().reduced:  # The fireball over the smoke (P773); reduced keeps the smoke only.
			flashes.add_fireball(_life(), Vector2(x, y), size, age, _look[slot] & 255)
	elif kind == Kind.BOMB:
		var fall: float = float(age) / float(lifetime_ms(Kind.BOMB))
		_bombs.plan(slot, Vector2(x, y), Vector2(_geo[at + 2], _geo[at + 3]), size, fall)
	else:
		var left: float = 1.0 - float(age) / float(lifetime_ms(Kind.FADE))
		_add_quad(REGION_PUFF, x, y, size, FADE_ALPHA * left)


## The muzzle flash of `slot` (`size`: the weapon's `flash_px`), `age` ms old (P888): a GLOW halo
## round the muzzle and a JET core along the shot's heading (the slot's end x), hot at age 0.
## Reduced effects have no material: the old FLASH sprite.
func _plan_muzzle(slot: int, age: int, size: float) -> void:
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	var alpha: float = hold_then_fade(age, settings.muzzle_hold_ms, settings.muzzle_life_ms)
	var at: int = slot * GEO_STRIDE
	var origin: Vector2 = Vector2(_geo[at], _geo[at + 1])
	if settings.reduced:
		_add_quad(REGION_FLASH, origin.x, origin.y, size, alpha)
		return
	flashes.add_muzzle(settings, origin, _geo[at + 2], _geo[at + 3], size, alpha, _look[slot] & 255)


## The impact flash of `slot` (`size`: its base side), `age` ms old (P888): a GLOW halo and a
## smaller GLOW core on the landing point (a radial burst, no hard edge). Reduced: nothing.
func _plan_impact_flash(slot: int, age: int, size: float) -> void:
	var settings: LifeSettings = life if life != null else DEFAULT_LIFE
	if settings.reduced:
		return
	var alpha: float = hold_then_fade(
		age, settings.impact_flash_hold_ms, settings.impact_flash_life_ms
	)
	var at: int = slot * GEO_STRIDE
	var origin: Vector2 = Vector2(_geo[at], _geo[at + 1])
	flashes.add_impact(settings, origin, size, alpha, _look[slot] & 255)


func _add_line(x: float, y: float, end_x: float, end_y: float, width: float, color: Color) -> void:
	var at: int = _lines * 4
	_line_points[at] = x
	_line_points[at + 1] = y
	_line_points[at + 2] = end_x
	_line_points[at + 3] = end_y
	_line_width[_lines] = width
	_line_color[_lines] = color
	_lines += 1


## The flipbook cell at `age` ms of a `life_ms` life: `FxRegions.once_frame`, the rule `FxRing`
## picks a once-over-the-life frame by.
static func flipbook_frame(age: int, life_ms: int) -> int:
	return FxRegions.once_frame(float(age) / float(life_ms))


## A square quad whose flipbook's base anchor (a share of the cell, `_anchor_share`) is on (x, y):
## the smoke or dust rises from the point. `target` is the width the late frames end at; the quad
## is 1 / the strip's fill times it (`FLIPBOOK_FILL`). A strip left out of the page adds no quad.
func _add_flipbook(
	region: int, frame: int, x: float, y: float, target: float, alpha: float
) -> void:
	if _strips[region - REGION_SMOKE].size == Vector2.ZERO:
		return
	var share: Vector2 = _anchor_share[region - REGION_SMOKE]
	var size: float = target / FLIPBOOK_FILL[region - REGION_SMOKE]
	_add_quad(region, x - share.x * size + 0.5 * size, y - share.y * size + 0.5 * size, size, alpha)
	_quad_frame[_quads - 1] = frame


## A square quad of side `size` centred on (x, y).
func _add_quad(region: int, x: float, y: float, size: float, alpha: float) -> void:
	var at: int = _quads * 4
	_quad_rect[at] = x - 0.5 * size
	_quad_rect[at + 1] = y - 0.5 * size
	_quad_rect[at + 2] = size
	_quad_rect[at + 3] = size
	_quad_region[_quads] = region
	_quad_frame[_quads] = 0
	_quad_alpha[_quads] = alpha
	_quads += 1


## Flipbook quad `index`'s cell on the page, from the strips cached in `_strips`.
func _cell(which: int, index: int) -> Rect2:
	var strip: Rect2 = _strips[which - REGION_SMOKE]
	return Rect2(
		strip.position + Vector2(_quad_frame[index] * FxRegions.CELL, 0.0),
		strip.size / Vector2(FxRegions.FRAMES, 1.0)
	)


func _draw() -> void:
	_drawn_lines = 0
	_drawn_quads = 0
	for index: int in _lines:
		draw_line(line_from(index), line_to(index), line_color(index), line_width(index), true)
		_drawn_lines += 1
	var page: Texture2D = _page.texture()
	for index: int in _quads:
		var tint: Color = Color(1.0, 1.0, 1.0, _quad_alpha[index])
		var which: int = _quad_region[index]
		var region: Rect2 = _page_regions[which] if which < REGION_SMOKE else _cell(which, index)
		draw_texture_rect_region(page, quad_rect(index), region, tint)
		_drawn_quads += 1
	_bombs.draw(self, page)  # The falling bombs, over the flashes and the dust (P887).
