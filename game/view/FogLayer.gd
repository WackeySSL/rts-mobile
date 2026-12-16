class_name FogLayer
extends Sprite2D
## The fog of war over the map (ADR 0010 section 2, ADR 0023 section 2, assets/art/STYLE.md "Fog and
## terrain"): one RGBA8 texel of black per tile, filtered linearly, so an edge is soft across one
## tile. The layer draws under `IsoProjection.cell_to_px()`, which turns each texel into a tile's
## diamond, so the soft edge runs along the diamonds. A texel's alpha is 255 on a tile the local
## player never saw, `explored_alpha` (140) on one it saw before and 0 on one it sees. The layer
## lies on the ground at z 4: over the terrain, the decals, the shadows and the rings and under
## every object (ADR 0023 section 2's table), which the scene sets. Objects need no fog of their
## own: enemy rigs, bars and projectiles are drawn only where the local player sees them (the
## static helpers below), and own units always stand on seen tiles.
##
## It reads only `runner.snapshot.fog` (ADR 0012 section 3). A new match (`match_serial`, which
## also brings another map size), another local player or explored alpha, an overflowed dirty list
## or a gap in the ticks rebuilds the whole image from `visible` and `explored`; every other change
## patches the cells in the player's dirty list, once for each published tick (`runner.ticked`, so
## no list is skipped when a frame plays several ticks), and only when `version_of(local_player)`
## has changed. `start()` publishes its tick-0 snapshot without `ticked`, and the first update of a
## player empties the list of its initial stamp, so the image is built from the grids at the start
## of a match and not from a list. The patch writes the alpha bytes of a reused array, then uploads
## it (`set_data` and `ImageTexture.update`).
##
## The satellite sweep (P235) lifts or restores the fog of the whole map in one step. When the local
## player's sweep begins, pauses or resumes (`snapshot.reveal` of the local player turning to or
## from ON), the tiles do not jump: for `life.reveal_fade_ms` (data, both
## ways alike) each texel's alpha moves from what the image showed to the new target, and the
## per-tick patches keep writing the target meanwhile. A new match, another player or explored
## alpha, or a gap in the ticks, ends a fade at once.
##
## The CPU-side image is `image()`: tests read it, never the texture, which reads back stale after
## `update()`. The static helpers are the one place that decides what a player sees, for the layers
## that hide what the fog covers (`UnitLayer`, `ProjectileLayer`, `EffectsLayer`, and the picking of
## the input lane): a snapshot with no map, or a player the fog has no grid for, has nothing to hide
## behind, so everything is seen.

## The cells `_paint` just wrote (the whole grid on a rebuild): `WallLayer` switches the raised
## walls' fog state from them (ADR 0053 A6). Read the target with `target_alpha`.
signal painted(cells: PackedInt32Array)

const UNEXPLORED_ALPHA: int = 255
const VISIBLE_ALPHA: int = 0
const BYTES_PER_TEXEL: int = 4  ## RGBA8: the colour bytes are the veil's and the alpha is the last.
const ALPHA_BYTE: int = 3

@export var runner: MatchRunner
## The alpha of a tile that was seen and is not now (STYLE.md). One value to change by eye.
@export var explored_alpha: int = 140
## The colour of the veil, the same for all three states (ADR 0035 section 1, P215): a dark cool
## blue-grey, luminance about 33. The one home of the value; `WallLayer` tints a dimmed wall toward
## it. Written into the colour bytes of every texel at a rebuild (high ground takes `relief_look`'s
## veil instead, row 241b); the alpha alone carries the state.
@export var fog_rgb: Color = Color("1B2430")
@export var life: LifeSettings  ## `reveal_fade_ms`; the data file when unset.
## The veil's colour over high ground (`ReliefLook`, row 241b); the data file when unset. A map with
## no height layer keeps `fog_rgb` everywhere.
@export var relief_look: ReliefLook

## The microsecond clock that times an update. Tests replace it.
var usec_clock: Callable = Time.get_ticks_usec
## The millisecond clock that times a fade. Tests replace it.
var msec_clock: Callable = Time.get_ticks_msec
## The frame counter that limits a fade to one blend a frame. Tests replace it.
var frame_clock: Callable = Engine.get_process_frames

var _serial: int = -1  ## match_serial of the image.
var _player: int = 0  ## The local player the image shows.
var _shade: int = -1  ## The explored alpha the image was painted with.
var _cols: int = 0
var _rows: int = 0
var _version: int = -1  ## version_of(local player) at the last update.
var _tick: int = -1  ## Tick of the last snapshot looked at.
var _bytes: PackedByteArray = PackedByteArray()  ## RGBA8 of the image, reused by every update.
var _all_cells: PackedInt32Array = PackedInt32Array()  ## 0 .. cells - 1, for a rebuild.
var _image: Image = Image.new()
var _texture: ImageTexture = null
var _uploads: int = 0
var _updates: int = 0  ## Updates of the image so far: an upload, or a patch that changed nothing.
var _changed: PackedInt32Array = PackedInt32Array()  ## The cells a patch changed, made once.
var _rebuilds: int = 0
var _update_usec: int = 0
var _on: bool = false  ## The local player's sweep was ON at the last look.
var _fading: bool = false
var _fade_from: PackedByteArray = PackedByteArray()  ## The image's bytes when the fade began.
var _goal: PackedByteArray = PackedByteArray()  ## The bytes the image is fading to.
var _fade_start_ms: int = 0
var _last_blend_frame: int = -1


func _ready() -> void:
	if life == null:
		life = load("res://data/life_settings.tres")
	centered = false
	transform = IsoProjection.cell_to_px()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if runner != null:
		runner.ticked.connect(_on_ticked)
	_sync()


## Looks again, for a match that `start()` began since the last tick: the new match's first
## snapshot comes with no `ticked`.
func _process(_delta: float) -> void:
	var uploads: int = _uploads
	_sync()
	if _fading and _uploads == uploads:  # `_sync` blended it already when it uploaded.
		var began: int = int(usec_clock.call())
		var blended: int = _uploads
		_blend()
		if _uploads != blended:
			_update_usec = int(usec_clock.call()) - began


## The local player the layers hide for: `runner.scenario.local_player`, 1 without a scenario.
static func local_player_of(source: MatchRunner) -> int:
	return source.scenario.local_player if source.scenario != null else 1


## Whether `fog` has a grid for `player` on a map: false for a snapshot with no map (a fresh
## FogGrid has no cells) and for a player the fog was not sized for.
static func covers(fog: FogGrid, player: int) -> bool:
	return fog.cells > 0 and player >= 1 and player <= fog.player_count


## Whether `player` sees the point (x, y), in milli-tiles, in `snap`: the visible count of its
## cell, which comes from `snap.cell_of` and no formula of the caller's. True when the fog does not
## cover the player. For code outside loops; a loop over rows aliases `fog.visible` itself.
static func is_seen(snap: MatchSnapshot, player: int, x: int, y: int) -> bool:
	var fog: FogGrid = snap.fog
	if not covers(fog, player):
		return true
	return fog.visible[(player - 1) * fog.cells + snap.cell_of(x, y)] > 0


## Updates so far: every upload, and every patch that changed no tile (the perf card's fog update
## is counted by it, a frame with none reads no time).
func update_count() -> int:
	return _updates


## Uploads of the image so far: the first one, every patch that changed a tile and every rebuild.
func upload_count() -> int:
	return _uploads


## Full rebuilds so far (a patch is not one).
func rebuild_count() -> int:
	return _rebuilds


## Microseconds the last update took, a rebuild or a patch (the perf card's fog update). It keeps
## its value until the next update, so a sampler takes one reading per update, on a frame where
## `upload_count()` rose, and not one per frame.
func last_update_usec() -> int:
	return _update_usec


## The alpha `cell` is painted to or fading to (the fade's goal): 0 seen, `explored_alpha` explored,
## 255 never explored. 0 for a cell outside the image.
func target_alpha(cell: int) -> int:
	var bytes: PackedByteArray = _goal if _fading else _bytes
	var at: int = cell * BYTES_PER_TEXEL + ALPHA_BYTE
	return bytes[at] if cell >= 0 and at < bytes.size() else VISIBLE_ALPHA


## The CPU-side image that is uploaded: cols x rows, the alpha of each tile in RGBA8.
func image() -> Image:
	return _image


func _on_ticked(_tick_number: int) -> void:
	_sync()


## Brings the image up to `runner.snapshot`: nothing while the local player's version is the one
## the image has, a patch of the dirty list when it changed, a rebuild when a patch cannot be
## trusted.
func _sync() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	var fog: FogGrid = snap.fog
	var player: int = local_player_of(runner)
	if not covers(fog, player):
		_blank()
		return
	var shade: int = clampi(explored_alpha, 0, 255)
	var version: int = fog.version_of(player)
	var other: bool = snap.match_serial != _serial or player != _player or shade != _shade
	var on: bool = player < snap.reveal.size() and snap.reveal[player] == Reveal.State.ON
	var previous_tick: int = _tick
	_tick = snap.tick
	var flipped: bool = on != _on
	_on = on  # Also when no tile changed: a later patch is no flip.
	if other:
		_fading = false
	if not other and version == _version:
		return
	if not other and flipped and snap.tick == previous_tick + 1:
		_begin_fade()  # The sweep turned on or off in this step: the flip is in the dirty list.
	elif other or snap.tick != previous_tick + 1:
		_fading = false
	var began: int = int(usec_clock.call())
	var changed: int = 1  # A rebuild always uploads.
	if other or fog.dirty_overflowed(player) or snap.tick != previous_tick + 1:
		_rebuild(fog, player, shade, snap.height)
		_serial = snap.match_serial
		_player = player
		_shade = shade
		_rebuilds += 1
	else:
		changed = _paint(fog, player, shade, fog.dirty_cells(player))
	_version = version
	if _fading:
		_blend()
	elif changed > 0:
		_upload()
	else:
		_updates += 1  # A re-stamp that left every tile as it was: nothing to upload.
	_update_usec = int(usec_clock.call()) - began


## No grid to draw: no texture, and a later grid rebuilds from nothing.
func _blank() -> void:
	_serial = -1
	_fading = false
	if _texture != null:
		texture = null
		_texture = null
		_image = Image.new()


## Paints every tile of the player's grid. The size of the image follows the fog's. The colour
## bytes are `fog_rgb`, or on a map with a height layer `heights` the look's veil of each HIGH and
## CLIFF cell, so the plateaus' outline shows through the fog (static map data: it hides nothing).
func _rebuild(fog: FogGrid, player: int, shade: int, heights: PackedByteArray) -> void:
	if fog.cols != _cols or fog.rows != _rows:
		_cols = fog.cols
		_rows = fog.rows
		_all_cells = PackedInt32Array(range(fog.cells))
		_changed.resize(fog.cells)
		_bytes.resize(fog.cells * BYTES_PER_TEXEL)  # New bytes are 0; the colour is set below.
	var red: int = fog_rgb.r8
	var green: int = fog_rgb.g8
	var blue: int = fog_rgb.b8
	for at: int in range(0, _bytes.size(), BYTES_PER_TEXEL):  # The colour bytes: once a rebuild.
		_bytes[at] = red
		_bytes[at + 1] = green
		_bytes[at + 2] = blue
	if heights.size() == fog.cells:
		_tint_relief(heights)
	_paint(fog, player, shade, _all_cells, true)


## Writes the look's veil colour into the colour bytes of every HIGH and CLIFF cell of `heights`.
func _tint_relief(heights: PackedByteArray) -> void:
	if relief_look == null:
		relief_look = ReliefLook.load_default()
	var high: Color = relief_look.fog_high
	var cliff: Color = relief_look.fog_cliff
	for cell: int in heights.size():
		var level: int = heights[cell]
		if level != MapRelief.HIGH and level != MapRelief.CLIFF:
			continue
		var colour: Color = high if level == MapRelief.HIGH else cliff
		var at: int = cell * BYTES_PER_TEXEL
		_bytes[at] = colour.r8
		_bytes[at + 1] = colour.g8
		_bytes[at + 2] = colour.b8


## Writes the alpha of each cell of `cells` from the player's visible counts and explored bytes.
## A patch (not `all`, a rebuild) writes and hands on only the tiles whose alpha is not the one
## they have, since the dirty list also holds tiles that flipped and flipped back in the update
## (a re-stamp's overlap); returns how many it changed (a rebuild: all).
func _paint(
	fog: FogGrid, player: int, shade: int, cells: PackedInt32Array, all: bool = false
) -> int:
	var base: int = (player - 1) * fog.cells
	var counts: PackedInt32Array = fog.visible
	var seen: PackedByteArray = fog.explored
	var bytes: PackedByteArray = _goal if _fading else _bytes
	var changed: int = 0
	for cell: int in cells:
		var alpha: int = UNEXPLORED_ALPHA
		if seen[base + cell] != 0:
			alpha = shade
		if counts[base + cell] > 0:
			alpha = VISIBLE_ALPHA
		var at: int = cell * BYTES_PER_TEXEL + ALPHA_BYTE
		if all or bytes[at] != alpha:
			bytes[at] = alpha
			_changed[changed] = cell
			changed += 1
	if all:
		painted.emit(cells)
	elif changed > 0:
		painted.emit(_changed.slice(0, changed))
	return changed


## Starts a fade from what the image shows now; the goal begins equal and the paints move it.
func _begin_fade() -> void:
	var ms: int = 0 if life == null else life.reveal_fade_ms
	if ms <= 0 or _bytes.is_empty():
		_fading = false
		return
	if not _fading:  # A fade already running keeps its goal, which every paint has kept current.
		_goal = _bytes.duplicate()
	_fading = true
	_fade_from = _bytes.duplicate()
	_last_blend_frame = -1
	_fade_start_ms = int(msec_clock.call())


## Writes the image between `_fade_from` and `_goal` for the time that has passed, uploads it, and
## ends the fade on the goal. The texels' alpha bytes only: the colour bytes stay as the rebuild
## wrote them.
func _blend() -> void:
	var ms: int = maxi(life.reveal_fade_ms, 1)
	var frame: int = int(frame_clock.call())
	if frame == _last_blend_frame:  # One blend and upload a frame.
		return
	_last_blend_frame = frame
	var now: int = int(msec_clock.call())
	var share: float = clampf(float(now - _fade_start_ms) / ms, 0.0, 1.0)
	if share >= 1.0:
		_bytes = _goal.duplicate()
		_fading = false
	else:
		var bytes: PackedByteArray = _bytes
		var from: PackedByteArray = _fade_from
		var goal: PackedByteArray = _goal
		for at: int in range(ALPHA_BYTE, bytes.size(), BYTES_PER_TEXEL):
			bytes[at] = from[at] + roundi((goal[at] - from[at]) * share)
	_upload()


## True while the image fades (tests).
func is_fading() -> bool:
	return _fading


func _upload() -> void:
	_image.set_data(_cols, _rows, false, Image.FORMAT_RGBA8, _bytes)
	if _texture != null and _texture.get_width() == _cols and _texture.get_height() == _rows:
		_texture.update(_image)
	else:
		_texture = ImageTexture.create_from_image(_image)
		texture = _texture
	_uploads += 1
	_updates += 1
