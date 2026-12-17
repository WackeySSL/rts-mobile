class_name CrushFx
extends Node2D
## A squad run over by a vehicle (row 255 CRUSH2, ADR 0070 section 5, plan section 6): a CRUSHED
## record `[13, victim id, x, y, type, victim owner, crusher id, crusher owner]` plays a squashed
## fade, the infantry fade's puff pressed flat and wide on the ground, and a puff of our `dust`
## flipbook, in place of the plain infantry fade. REMOVE writes the victim's DIED after it in the
## same tick; `EffectsLayer` skips that DIED (`crushed`), every other DIED is unchanged.
##
## Fog as for a death: the victim's owner always sees it, others where the tile is seen (or the
## layer's `reveal_enemies`). Reduced effects keep the squashed fade and drop the dust. A fixed
## ring of `CAPACITY` slots, made once: no node and no allocation per event (rule 6). The layer
## that adds this node gives it the runner, the sorted world, the look numbers and the clock.

## `World.Event.CRUSHED` (ADR 0070 section 5). CRUSH1 adds it to the sim; until then the view
## reads the contract's number (`tests/view/test_crush_fx.gd` pins the two equal once it exists).
const CRUSHED_EVENT: int = 13
const CAPACITY: int = 24
## The squashed fade: the infantry fade's puff (`EffectsLayer.FADE_PX`) drawn `SQUASH_WIDE` times
## as wide and `SQUASH_FLAT` times as tall, sitting on the ground point, fading from
## `EffectsLayer.FADE_ALPHA` to 0 over `SQUASH_MS`.
const SQUASH_WIDE: float = 1.6
const SQUASH_FLAT: float = 0.4
const SQUASH_MS: int = 700
## The dust puff: its late frames `DUST_PX` wide, full for `DUST_HOLD_MS`, gone at `DUST_MS`.
const DUST_PX: float = 40.0
const DUST_MS: int = 600
const DUST_HOLD_MS: int = 150

## The effects layer this node draws in; set before it enters the tree.
var layer: EffectsLayer

var _page: FxPage = FxPage.shared()
var _puff: Rect2 = _page.effects_regions([&"puff"])[0]
var _dust: Rect2 = _page.region(FxPage.strip_key(&"dust"))
var _dust_anchor: Vector2 = FxRegions.anchor(&"dust") / float(FxRegions.CELL)
var _serial: int = -1
var _head: int = 0
var _count: int = 0
var _born: PackedInt64Array = PackedInt64Array()
var _at: PackedVector2Array = PackedVector2Array()  ## Each slot's ground point, world px.
## The frame's plan: up to two quads a slot, sized once.
var _rects: Array[Rect2] = []
var _regions: Array[Rect2] = []
var _alphas: PackedFloat32Array = PackedFloat32Array()
var _quads: int = 0


func _init() -> void:
	_born.resize(CAPACITY)
	_at.resize(CAPACITY)
	_rects.resize(2 * CAPACITY)
	_regions.resize(2 * CAPACITY)
	_alphas.resize(2 * CAPACITY)


func _ready() -> void:
	if layer != null and layer.runner != null:
		layer.runner.ticked.connect(_on_ticked)


## Whether this tick's `events` crush unit `id`: its DIED then plays nothing more.
static func crushed(events: PackedInt32Array, id: int) -> bool:
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == CRUSHED_EVENT and events[at + 1] == id:
			return true
	return false


## Crushes alive now by the layer's clock.
func active_count() -> int:
	var now: int = int(layer.clock.call())
	var alive: int = 0
	for step: int in _count:
		alive += int(now - _born[_slot(step)] < SQUASH_MS)
	return alive


## Live crush `index`'s ground point (world px), oldest first; for the tests.
func point(index: int) -> Vector2:
	return _at[_slot(index)]


## Quads planned for this frame: a squashed fade each, and a dust puff each unless reduced.
func quad_count() -> int:
	return _quads


## Quad `index`'s rect (world px), cell on the effects page and alpha; for the tests.
func quad_rect(index: int) -> Rect2:
	return _rects[index]


func quad_region(index: int) -> Rect2:
	return _regions[index]


func quad_alpha(index: int) -> float:
	return _alphas[index]


## Plans the frame's quads (the ring empties once its newest crush is over) and redraws while any
## is planned or was drawn.
func _process(_delta: float) -> void:
	var had: int = _quads
	plan()
	if had > 0 or _quads > 0:
		queue_redraw()


## Fills the quad arrays from the ring, oldest first; allocates nothing.
func plan() -> void:
	_quads = 0
	if _count == 0:
		return
	if layer.runner != null and layer.runner.snapshot != null:
		_follow_match(layer.runner.snapshot)  # A new match starts empty, before its first tick.
		if _count == 0:
			return
	var now: int = int(layer.clock.call())
	if now - _born[_slot(_count - 1)] >= SQUASH_MS:
		_count = 0  # The newest is over, so all are.
		return
	var reduced: bool = layer.life != null and layer.life.reduced
	for index: int in _count:
		var slot: int = _slot(index)
		var age: int = maxi(now - _born[slot], 0)
		if age >= SQUASH_MS:
			continue
		var ground: Vector2 = _at[slot]
		var wide: float = EffectsLayer.FADE_PX * SQUASH_WIDE
		var tall: float = EffectsLayer.FADE_PX * SQUASH_FLAT
		var fade: float = EffectsLayer.FADE_ALPHA * (1.0 - float(age) / float(SQUASH_MS))
		_add(Rect2(ground - Vector2(0.5 * wide, tall), Vector2(wide, tall)), _puff, fade)
		if reduced or age >= DUST_MS or _dust.size == Vector2.ZERO:
			continue
		var side: float = DUST_PX / FxRegions.FILL[&"dust"]
		var frame: int = FxRegions.once_frame(float(age) / float(DUST_MS))
		var cell: Rect2 = Rect2(
			_dust.position + Vector2(frame * FxRegions.CELL, 0.0),
			_dust.size / Vector2(FxRegions.FRAMES, 1.0)
		)
		var corner: Vector2 = ground - _dust_anchor * side
		var alpha: float = EffectsLayer.hold_then_fade(age, DUST_HOLD_MS, DUST_MS)
		_add(Rect2(corner, Vector2(side, side)), cell, alpha)


func _on_ticked(_tick: int) -> void:
	var snap: MatchSnapshot = layer.runner.snapshot
	if snap == null:
		return
	_follow_match(snap)
	var events: PackedInt32Array = snap.events
	var viewer: int = FogLayer.local_player_of(layer.runner)
	var now: int = int(LifeClock.tick_ms(snap.tick))
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] != CRUSHED_EVENT:
			continue
		var x: int = events[at + 2]
		var y: int = events[at + 3]
		var own: bool = events[at + 5] == viewer
		if own or layer.reveal_enemies or FogLayer.is_seen(snap, viewer, x, y):
			_push(now, x, y)


## Empties the ring when `snap` is of another match than the one it holds.
func _follow_match(snap: MatchSnapshot) -> void:
	if snap.match_serial != _serial:
		_serial = snap.match_serial
		_count = 0


## Takes the next slot, the oldest once the ring is full.
func _push(now: int, x: int, y: int) -> void:
	var lift: int = layer.world_sort.relief.lift_at(x, y) if layer.world_sort != null else 0
	_born[_head] = now
	_at[_head] = IsoProjection.ground_to_px(x, y) - Vector2(0.0, lift)
	_head = (_head + 1) % CAPACITY
	_count = mini(_count + 1, CAPACITY)


## The ring index of the `index`-th live slot, oldest first.
func _slot(index: int) -> int:
	return (_head - _count + index + CAPACITY) % CAPACITY


func _add(rect: Rect2, region: Rect2, alpha: float) -> void:
	_rects[_quads] = rect
	_regions[_quads] = region
	_alphas[_quads] = alpha
	_quads += 1


func _draw() -> void:
	var page: Texture2D = _page.texture()
	for index: int in _quads:
		var tint: Color = Color(1.0, 1.0, 1.0, _alphas[index])
		draw_texture_rect_region(page, _rects[index], _regions[index], tint)
