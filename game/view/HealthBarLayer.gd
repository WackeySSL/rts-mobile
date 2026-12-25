class_name HealthBarLayer
extends Node2D
## Health bars over the units of the runner's published snapshot (assets/art/STYLE.md "Health
## bars"). A bar shows over a unit that is selected (`unit_layer.is_ringed`) and over one that
## lost hp within the last RECENT_MS (`unit_layer.hit_time_ms`, on the unit layer's frame clock).
## Own bars are plain, enemy bars have a notch in the top edge, which is the cue that does not
## rely on colour. Every bar is filled rects only and is drawn in one `_draw()` (ADR 0011 section
## 3, z 30 in ADR 0023 section 2, over the sorted world). The layer reads `runner.snapshot` and
## the unit layer's per-row answers, and it brings the unit layer's rows up to the snapshot once at
## the start of a frame (`sync_rows`), so the tree order of the two layers does not matter.
##
## A unit that the unit layer does not show (an enemy in the fog) gets no bar, whatever its hp did.
## A row with a footprint is a building (P115): its bar is the width of its footprint (24, 40 and
## 56 dp for 1x1, 2x2 and 3x3, STYLE.md "Health bars"), centred on its footprint centre, and stands
## the sheet's `bar_lift_px` above it (`building_layer.bar_lift_px`). It shows for the same few
## seconds after a hit and while the building is selected (`building_layer.is_selected`, P115b),
## and all the time while a complete building (`build_left` 0) is under its max hp (P890, own and
## enemy alike: how damaged a building is can always be seen); a site, whose hp rises as it is
## built, keeps the selected-or-hit rule. Every building bar shows only while
## `building_layer.is_shown`: an enemy building whose footprint the fog hides has none.
## A selected building also gets its frame (P115b, ADR 0023 section 3): four brackets round the
## silhouette box (`building_layer.frame_box`), each arm FRAME_THICK_DP thick and at most
## FRAME_ARM_DP long, white with a dark edge for an own building and the enemy bar's colour for an
## enemy one.
## The frames are planned after the bars, in the same arrays: the rects from `frame_first_rect()`
## on, FRAME_RECTS for each of `frame_count()` frames, outline first.
## A building a Dusk Array switched off (`offline_until` above the snapshot's tick, P112b, ADR
## 0023 section 10) wears the offline glyph (`glyph_offline.svg`, GLYPH_DP square, amber) for as
## long as it is off, hit or not, over the place of its bar and centred on its footprint centre; an
## enemy one only while `building_layer.is_shown`. The glyphs are planned after the frames and
## painted after the rects, as `glyph_count()` squares at `glyph_rect(i)`. While the local player's
## published `power_used` is above its `power_made` (low power, P89, ADR 0025 section 8) every own
## defence (a complete building with a weapon, power use or not) wears the offline glyph too, and
## every other own building that uses power (`PowerConsumers`, the card's rows) wears the
## low-power map
## glyph (`glyph_low_power_map.svg`, tinted `low_power_color`), planned after the offline ones at
## the same place; nothing is dimmed.
## An own complete building whose repair switch is on (`Mend`, ADR 0037 section 4, P272: `cargo` of
## a row with a footprint) wears the wrench (`glyph_repair_map.svg`, green), planned last. It stands
## at the same place, one glyph higher where another glyph holds it. Only the local player's: an
## enemy building's switch is never read, so it shows no wrench.
##
## An own selected aircraft whose type has a shot cap (`type_ammo` above 0, a bomber) wears its
## ammo pips (UF1) in a row over its bar: one PIP_DP square for each shot of its cap (`type_ammo`
## plus the owner's `mod_ammo`, as `Air` counts it), a filled one for each shot left and a bare
## track for each one used, so a bomber that rearms on its pad fills them up one by one. An
## enemy's are never shown, and neither are the pips of a fighter (no cap). The pips are planned
## after the frames, two rects each (the dark edge, then the inside) from `pip_first_rect()` on;
## `pip_count`, `pip_rect` and `pip_full` read them.
##
## A bar is sized in dp, so it looks the same at every zoom: world px per dp is the base px per dp
## over the camera zoom. It is centred on its unit's projected ground point (`IsoProjection`, ADR
## 0023 section 1), and its bottom edge is l x zoom + 1 dp above that point on the screen, l the
## lift of the top of the unit's frame (`unit_layer.bar_lift_px`, the sheet's `bar_lift_px`). The
## ring does not place it.
## Every bar wears a thin tick at each damage-stage line (`life.building_stage_percent`, 67 and 34
## today, P207, STYLE.md "Health bars"): 1 dp wide inside the edge, on the last fill column of a bar
## filled to that line, dark over the fill and lighter on the empty track. A tick is one more rect
## of the same pass.
## A bar whose unit stands still and that shows what it showed keeps its rects from the frame before
## (row 274): they are still in the arrays, at the same place, so nothing is worked out. One whose
## unit moved gets new places only. A new zoom, dp, palette, match or place in the plan makes all of
## it anew.
## `_process` plans the rects of the frame in reused packed arrays and `_draw` paints that plan
## through the same accessors, so a frame creates no object and tests read the plan (`rect_count`,
## `rect_at`) and what was painted (`drawn_count`).

const VEHICLE_WIDTH_DP: int = 22
const INFANTRY_WIDTH_DP: int = 16
## The width of each bar class: a vehicle, an infantry squad, then a 1x1, a 2x2 and a 3x3 building
## (a larger footprint takes the last).
const CLASS_WIDTH_DP: Array[int] = [VEHICLE_WIDTH_DP, INFANTRY_WIDTH_DP, 24, 40, 56]
const INFANTRY_CLASS: int = 1
const BUILDING_CLASS: int = 2  ## A 1x1 building's class; a footprint of n has class 1 + n.
const HEIGHT_DP: int = 6
const GAP_DP: int = 1  ## Between the bar's bottom edge and the sprite.
const NOTCH_WIDTH_DP: int = 4  ## An enemy bar's notch, open in the top edge.
const NOTCH_DEPTH_DP: int = 2
const EDGE_DP: int = 1  ## The dark edge round the interior.
const RECENT_MS: int = 3000  ## A hit unit shows its bar for this long (inclusive).
## An enemy bar's shape: three edge rects and three fill rects. The damage-stage ticks (P207) come
## on top, one rect for each line of `LifeSettings.building_stage_percent` (`_tick_count()`).
const MAX_RECTS_PER_BAR: int = 6
const SHAPE_STRIDE: int = 5  ## A shape lists rects as x, y, w, h and 0 (edge) or 1 (fill) in dp.
const FRAME_ARM_DP: int = 12  ## The longest arm of a frame's bracket.
const FRAME_THICK_DP: int = 2
const FRAME_RECTS: int = 16  ## Two arms for each of four corners, each as an outline and a fill.
## The offline glyph (assets/art/STYLE.md "Icons and glyphs": 32 dp for a glyph on the map, drawn
## tinted with its seat) and its gap over the bar's place.
const GLYPH: Texture2D = preload("res://assets/art/svg/icons/glyph_offline.svg")
const LOW_GLYPH: Texture2D = preload("res://assets/art/svg/icons/glyph_low_power_map.svg")
const MEND_GLYPH: Texture2D = preload("res://assets/art/svg/icons/glyph_repair_map.svg")
const KIND_BUILDING: int = 1  ## The bits of `_kinds`.
const KIND_FLYER: int = 2
const KIND_GLYPH: int = 4  ## May wear a glyph: a building, or whatever uses power.
const GLYPH_DP: int = 32
const GLYPH_GAP_DP: int = 1
const PIP_DP: int = 5  ## An ammo pip's outer side, with the edge (UF1).
const PIP_GAP_DP: int = 2  ## Between two pips, and between the pips' row and the bar.
const MAX_PIPS: int = 8  ## A cap above this shows this many pips, so the row stays near the bar.

@export var runner: MatchRunner
@export var air_layer: AirLayer  ## Gives a selected flyer's ring and the height of its bar.
@export var unit_layer: UnitLayer  ## Gives the selection, the hit times, the camera and the clock.
## Says which buildings are shown and how high their bars stand; null: no building has a bar.
@export var building_layer: BuildingLayer
## The look: the fills are not team colours (STYLE.md). They are exports of this world-space layer
## and not theme items, like the team tints of `UnitLayer`, so a new palette edits them here.
@export var edge_color: Color = Color("1C2127")
@export var own_color: Color = Color("30A46C")  ## Fill of an own bar (ok).
@export var enemy_color: Color = Color("F5A524")  ## Fill of an enemy bar (warning).
@export var frame_color: Color = Color("FFFFFF")  ## Brackets of an own selected building.
@export var glyph_color: Color = Color("F5A524")  ## The offline glyph's tint (STYLE.md, warning).
## The low-power map glyph's tint (STYLE.md's tint table; the gallery's `GLYPH_TINTS` has it too).
@export var low_power_color: Color = Color("FF8A1F")
@export var mend_color: Color = Color("30A46C")  ## The wrench's tint (the gallery's table too).
@export var pip_color: Color = Color("FFFFFF")  ## A shot left: neither health's nor cargo's colour.
@export var pip_track_color: Color = Color("3A434D")  ## A shot used: the cargo bar's bare track.
## The damage-stage ticks (P207): dark where a tick crosses the fill, lighter on the empty track.
@export var tick_fill_color: Color = Color("12161A")
@export var tick_track_color: Color = Color("5B6773")
## The numbers of the life (the stage lines of the ticks); `BuildingLayer.DEFAULT_LIFE`, which is
## `data/life_settings.tres`, when unset, as the building layer's own `life` is.
@export var life: LifeSettings

## False holds the low-power glyphs back (a tutorial lesson shows them from its power beat).
var warn_low: bool = true
## The sub-phase stamps of the perf card (row 211 PR B), off unless the perf arena puts its own in.
var sink: PhaseMarks = PhaseMarks.new()

## Bars so far that kept the rects of the frame before, and rows the glyph passes read: what a test
## pins.
var bars_kept: int = 0
var glyph_visits: int = 0
var bars_projected: int = 0  ## Bars whose unit's place was worked out here, not taken from the rig.

var _dp_px: float = 1.0  ## Base px per dp, read when the window changes.
## Rect `i` of the frame: x, y, width and height in world px at 4i, and its colour. `_bars` holds
## the unit row of bar `k`, and `_bar_first` the first rect of bar `k` (one past the last at `k`
## = the bar count).
var _ring_mask: PackedByteArray = PackedByteArray()  ## 1 for a row with a ring, per plan.
var _kinds: PackedByteArray = PackedByteArray()  ## Per type: its KIND_ bits.
## The rows that may wear a glyph, and the match, rows and count that they and `_kinds` are for.
var _glyph_rows: PackedInt32Array = PackedInt32Array()
var _rows_of: Vector3i = Vector3i(-1, -1, -1)
var _row_ids: PackedInt32Array = PackedInt32Array()  ## The unit ids of those rows.
## What bar `k` of the last plan shows: its type and side, its hp, the point (milli-tiles) its unit
## stands on (x -1 for one that moves) and the lift of its type.
var _kept_look: PackedInt32Array = PackedInt32Array()
var _kept_hp: PackedInt32Array = PackedInt32Array()
var _kept_x: PackedInt32Array = PackedInt32Array()
var _kept_y: PackedInt32Array = PackedInt32Array()
var _kept_lift: PackedFloat32Array = PackedFloat32Array()
## What every bar of the last plan was made with: a change of any makes them all anew.
var _kept_unit: float = 0.0
var _kept_serial: int = -1
var _kept_field: ReliefField = null
var _kept_lines: PackedInt32Array = PackedInt32Array()
var _kept_colors: PackedColorArray = PackedColorArray()
var _geometry: PackedFloat32Array = PackedFloat32Array()
var _colors: PackedColorArray = PackedColorArray()
var _bars: PackedInt32Array = PackedInt32Array()
var _bar_first: PackedInt32Array = PackedInt32Array()
var _rects: int = 0
var _bar_count: int = 0
var _frames: int = 0
var _frame_first: int = 0  ## The first rect of the frames, which follow the bars' last.
var _none: PackedInt32Array = PackedInt32Array()  ## The selected buildings when there is no layer.
var _drawn: int = 0  ## Rects the last _draw painted.
var _glyph_at: PackedFloat32Array = PackedFloat32Array()  ## Top-left x, y of glyph `i` at 2i.
var _glyphs: int = 0
var _offline_glyphs: int = 0  ## The first glyphs are offline ones, then low-power ones.
var _marked: PackedByteArray = PackedByteArray()  ## 1 for a row that holds a glyph this frame.
var _power_glyphs: int = 0  ## The glyphs before the wrenches, which come last.
var _glyph_side: float = 0.0  ## World px, the same for every glyph of the frame.
var _drawn_glyphs: int = 0
var _pip_at: PackedFloat32Array = PackedFloat32Array()  ## Top-left x, y of pip `i` at 2i.
var _pip_full: PackedByteArray = PackedByteArray()  ## 1 for a shot left.
var _pips: int = 0
var _pip_side: float = 0.0  ## World px, the same for every pip of the frame.
var _pip_first: int = 0  ## The first rect of the pips, which follow the frames' last.
## The shapes, own and enemy for each class (index class + enemy x CLASS_WIDTH_DP.size()), made
## once: their rects (SHAPE_STRIDE ints each), the rect count and the width in dp.
var _shapes: Array[PackedInt32Array] = []
var _shape_rects: PackedInt32Array = PackedInt32Array()
var _shape_width: PackedInt32Array = PackedInt32Array()

@warning_ignore("integer_division")
func _init() -> void:
	_kept_colors.resize(5)
	for enemy: bool in [false, true]:
		for width: int in CLASS_WIDTH_DP:
			var shape: PackedInt32Array = _make_shape(enemy, width)
			_shapes.append(shape)
			_shape_rects.append(shape.size() / SHAPE_STRIDE)
			_shape_width.append(width)


func _ready() -> void:
	get_viewport().size_changed.connect(_read_dp)
	_read_dp()


func _process(_delta: float) -> void:
	var had_rects: bool = _rects > 0 or _glyphs > 0
	sink.mark(PhaseMarks.BAR_PLAN)
	_plan()
	sink.mark(PhaseMarks.BAR_PLANNED)
	if had_rects or _rects > 0 or _glyphs > 0:  # Pips come only with a bar.
		queue_redraw()


## The end (exclusive, in dp from the bar's left edge) of the fill of a unit with `hp` of `max_hp`
## on a bar `width` dp wide: the interior scaled by hp / max_hp and rounded, at least 1 dp while
## the unit lives, so a living unit always shows some fill. Integer rounding, halves up.
@warning_ignore("integer_division")
static func fill_end_dp(hp: int, max_hp: int, width: int) -> int:
	if hp <= 0 or max_hp <= 0:
		return EDGE_DP
	var inner: int = width - 2 * EDGE_DP
	return EDGE_DP + maxi(1, (2 * inner * mini(hp, max_hp) + max_hp) / (2 * max_hp))


## Rects planned for the last frame, and the bars they belong to.
func rect_count() -> int:
	return _rects


## Rects the last `_draw` painted: the plan of the frame it ran after.
func drawn_count() -> int:
	return _drawn


## The glyphs planned for the last frame (offline, low-power, then wrenches), how many the last
## `_draw` painted, and glyph `index`'s square in world px (layer coordinates).
func glyph_count() -> int:
	return _glyphs


func drawn_glyphs() -> int:
	return _drawn_glyphs


## How many of the planned glyphs are offline ones; low-power ones (P89) follow them, then the
## wrenches (P272b).
func offline_glyph_count() -> int:
	return _offline_glyphs


## Glyph `index`'s art and tint: the offline glyph in amber, then the low-power one in orange
## (#FF8A1F), then the wrench in green.
func glyph_texture(index: int) -> Texture2D:
	if index < _offline_glyphs:
		return GLYPH
	return LOW_GLYPH if index < _power_glyphs else MEND_GLYPH


func glyph_tint(index: int) -> Color:
	if index < _offline_glyphs:
		return glyph_color
	return low_power_color if index < _power_glyphs else mend_color


func glyph_rect(index: int) -> Rect2:
	return Rect2(_glyph_at[index * 2], _glyph_at[index * 2 + 1], _glyph_side, _glyph_side)


## The ammo pips planned for the last frame (UF1), the plan's index of their first rect, pip
## `index`'s square in world px and whether it is a shot left.
func pip_count() -> int:
	return _pips


func pip_first_rect() -> int:
	return _pip_first


func pip_rect(index: int) -> Rect2:
	return Rect2(_pip_at[index * 2], _pip_at[index * 2 + 1], _pip_side, _pip_side)


func pip_full(index: int) -> bool:
	return _pip_full[index] == 1


## The shot cap of row `row` of `snap`: its type's `type_ammo` plus the owner's `mod_ammo` (as
## `Air` counts it), 0 for a type without a cap.
static func ammo_cap(snap: MatchSnapshot, row: int) -> int:
	var type: int = snap.type_index[row]
	var cap: int = snap.type_ammo[type] if type < snap.type_ammo.size() else 0
	if cap <= 0:
		return 0
	return cap + Upgrades.pick(snap.mod_ammo, snap.type_ids.size(), snap.owner[row], type, 0)


func bar_count() -> int:
	return _bar_count


## The damage-stage lines in percent of max hp that every bar marks with a tick (P207).
func _stage_lines() -> PackedInt32Array:
	return (life if life != null else BuildingLayer.DEFAULT_LIFE).building_stage_percent


## How many ticks a bar wears: one for each line that stands inside the bar (above 0 and under 100).
func _tick_count() -> int:
	var count: int = 0
	for pct: int in _stage_lines():
		count += 1 if pct > 0 and pct < 100 else 0
	return count


## The frames of selected buildings in the last plan, and the plan's index of their first rect.
func frame_count() -> int:
	return _frames


func frame_first_rect() -> int:
	return _frame_first


## Rect `index` of the plan in world px (layer coordinates), and its colour.
func rect_at(index: int) -> Rect2:
	var at: int = index * 4
	return Rect2(_geometry[at], _geometry[at + 1], _geometry[at + 2], _geometry[at + 3])


func rect_color(index: int) -> Color:
	return _colors[index]


## The unit row of bar `bar`, and the range [first, end) of its rects in the plan.
func bar_row(bar: int) -> int:
	return _bars[bar]


func bar_first_rect(bar: int) -> int:
	return _bar_first[bar]


func bar_end_rect(bar: int) -> int:
	return _bar_first[bar + 1]


## The rects of a bar `width` dp wide, own or enemy (STYLE.md "Health bars"), as SHAPE_STRIDE ints
## each: the edge rects, then the fill rects of a full bar. Own: the box and its interior. Enemy:
## two shoulders and the foot of a notch (NOTCH_WIDTH_DP wide, NOTCH_DEPTH_DP deep, open in the
## top edge) for the edge, and for the fill a shoulder on each side of the notch over one strip.
@warning_ignore("integer_division")
static func _make_shape(enemy: bool, width: int) -> PackedInt32Array:
	var inner: int = width - 2 * EDGE_DP
	if not enemy:
		return PackedInt32Array(
			[0, 0, width, HEIGHT_DP, 0, EDGE_DP, EDGE_DP, inner, HEIGHT_DP - 2 * EDGE_DP, 1]
		)
	var shoulder: int = (width - NOTCH_WIDTH_DP) / 2
	var arm: int = shoulder - 2 * EDGE_DP
	var right: int = shoulder + NOTCH_WIDTH_DP
	var strip_y: int = NOTCH_DEPTH_DP + EDGE_DP
	return PackedInt32Array(
		(
			[0, 0, shoulder, HEIGHT_DP, 0]
			+ [right, 0, shoulder, HEIGHT_DP, 0]
			+ [shoulder, NOTCH_DEPTH_DP, NOTCH_WIDTH_DP, HEIGHT_DP - NOTCH_DEPTH_DP, 0]
			+ [EDGE_DP, EDGE_DP, arm, NOTCH_DEPTH_DP, 1]
			+ [right + EDGE_DP, EDGE_DP, arm, NOTCH_DEPTH_DP, 1]
			+ [EDGE_DP, strip_y, inner, HEIGHT_DP - strip_y - EDGE_DP, 1]
		)
	)


## What each type of `snap` is, as `WorldSort.is_building` and `is_flyer` say, and the rows that may
## wear a glyph: made again when the rows change (a row keeps its type while they do not). The bars
## of the last plan, `bars` of them, lose those of units that died; how many are left.
func _sync_kinds(snap: MatchSnapshot, bars: int) -> int:
	var rows: Vector3i = Vector3i(snap.match_serial, snap.rows_version, snap.type_index.size())
	if rows == _rows_of:
		return bars
	var went: PackedInt32Array = RowDrops.gone(_row_ids, snap.unit_id)
	var lost: bool = rows.x == _rows_of.x and not went.is_empty()  # The types are the match's.
	_rows_of = rows
	_row_ids = snap.unit_id
	if lost:
		RowDrops.follow(_glyph_rows, went)
		return _cut_bars(went, bars)
	RowDrops.walks += 1
	_kinds.resize(maxi(snap.type_foot_w.size(), snap.type_layer_bit.size()))
	for type: int in _kinds.size():
		var building: bool = WorldSort.is_building(snap, type)
		var consumer: bool = type < snap.type_power.size() and snap.type_power[type] < 0
		_kinds[type] = (
			(KIND_BUILDING if building else 0)
			| (KIND_FLYER if WorldSort.is_flyer(snap, type) else 0)
			| (KIND_GLYPH if building or consumer else 0)
		)
	_glyph_rows.clear()
	for row: int in snap.type_index.size():
		var type: int = snap.type_index[row]
		if type >= 0 and type < _kinds.size() and _kinds[type] & KIND_GLYPH:
			_glyph_rows.append(row)
	return bars


## Takes the bars of the rows `went` (part 9b) out of the last plan of `bars` bars, so that those
## behind them stand at their new places and may be kept; how many are left.
func _cut_bars(went: PackedInt32Array, bars: int) -> int:
	for index: int in range(went.size() - 1, -1, -1):
		var bar: int = _bars.slice(0, bars).bsearch(went[index])
		if bar < bars and _bars[bar] == went[index]:
			var first: int = _bar_first[bar]
			var rects: int = _bar_first[bar + 1] - first
			var colors: PackedColorArray = _colors.slice(first + rects)
			_colors.resize(first)
			_colors.append_array(colors)
			var geometry: PackedFloat32Array = _geometry.slice((first + rects) * 4)
			_geometry.resize(first * 4)
			_geometry.append_array(geometry)
			for keys: PackedInt32Array in [
				_bars, _bar_first, _kept_look, _kept_hp, _kept_x, _kept_y
			]:
				keys.remove_at(bar)
			_kept_lift.remove_at(bar)
			bars -= 1
			for behind: int in range(bar, bars + 1):
				_bar_first[behind] -= rects
		for behind: int in range(bar, bars):
			_bars[behind] -= 1
	return bars


## Makes the next plan of the types and the bars anew. For whoever edits a type table in a running
## match, which no match does: a row keeps its type, and a type what it is, until the rows change.
func _plan_anew() -> void:
	_rows_of = Vector3i(-1, -1, -1)
	_kept_serial = -1


## How many bars of the last plan a bar of this one, in world px `unit` per dp with the stage lines
## `lines`, may keep: all of them, or none when what they were made with changed.
func _kept_bars(last: int, unit: float, serial: int, lines: PackedInt32Array) -> int:
	var same: bool = unit == _kept_unit and serial == _kept_serial and lines == _kept_lines
	same = same and unit_layer.world_sort.relief == _kept_field  # What lifts them.
	same = same and _kept_colors[0] == edge_color and _kept_colors[1] == own_color
	same = same and _kept_colors[2] == enemy_color and _kept_colors[3] == tick_fill_color
	if same and _kept_colors[4] == tick_track_color:
		return last
	_kept_unit = unit
	_kept_serial = serial
	_kept_field = unit_layer.world_sort.relief
	_kept_lines = lines.duplicate()
	_kept_colors[0] = edge_color
	_kept_colors[1] = own_color
	_kept_colors[2] = enemy_color
	_kept_colors[3] = tick_fill_color
	_kept_colors[4] = tick_track_color
	return 0


func _read_dp() -> void:  # dp changes with the window.
	_dp_px = UiScale.base_px_per_dp()


## Plans the bars of the frame from the snapshot, the selection and the hit times. Allocates
## nothing in steady state: the arrays are only resized when there are more units than before.
func _plan() -> void:
	var old_bars: int = _bar_count  # What a bar of the last plan shows may still stand.
	_rects = 0
	_bar_count = 0
	_frames = 0
	_glyphs = 0
	_pips = 0
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null or unit_layer == null or unit_layer.camera == null:
		return
	unit_layer.sync_rows()  # One sync for the loop: the per-row answers below do not sync.
	if building_layer != null:
		building_layer.sync_rows()
	old_bars = _sync_kinds(snap, old_bars)
	var count: int = snap.unit_id.size()
	var chosen: PackedInt32Array = (
		building_layer.selected_ids() if building_layer != null else _none
	)
	# Sized by _bar_first, which the closing write below reaches at [bar count] even for 0 units.
	if _bar_first.size() < count + 1:
		_bars.resize(count)
		_bar_first.resize(count + 1)
		for keys: PackedInt32Array in [_kept_look, _kept_hp, _kept_x, _kept_y]:
			keys.resize(count)
		_kept_lift.resize(count)
	var lines: PackedInt32Array = _stage_lines()
	var rect_room: int = count * (MAX_RECTS_PER_BAR + _tick_count()) + chosen.size() * FRAME_RECTS
	if _colors.size() < rect_room:
		_geometry.resize(rect_room * 4)
		_colors.resize(rect_room)
	var unit: float = _dp_px / unit_layer.camera.zoom.x  # World px per dp.
	old_bars = _kept_bars(old_bars, unit, snap.match_serial, lines)
	var recent_since: int = int(unit_layer.clock.call()) - RECENT_MS
	var local_player: int = runner.scenario.local_player if runner.scenario != null else 1
	var alpha: float = runner.alpha()
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var hps: PackedInt32Array = snap.hp
	var max_hps: PackedInt32Array = snap.type_max_hp
	var armours: PackedInt32Array = snap.type_armour
	var prev_x: PackedInt32Array = snap.prev_pos_x
	var prev_y: PackedInt32Array = snap.prev_pos_y
	var cur_x: PackedInt32Array = snap.pos_x
	var cur_y: PackedInt32Array = snap.pos_y
	var sites: PackedInt32Array = snap.build_left
	var geometry: PackedFloat32Array = _geometry
	var colors: PackedColorArray = _colors
	var field: ReliefField = unit_layer.world_sort.relief  # A bar rides its unit up a plateau.
	var lifting: bool = not field.flat()
	# The per-row answers read once for the whole pass (row 211 PR B): the hit times, the ringed
	# rows as a mask, the table of what each type is, and whether an air ring or a chosen building
	# can matter at all; a row that none of them selects is skipped without a call.
	var hit_ms: PackedInt64Array = unit_layer.hit_times()
	unit_layer.fill_ring_mask(_ring_mask, count)
	var ring_mask: PackedByteArray = _ring_mask
	var kinds: PackedByteArray = _kinds
	var all_shown: bool = unit_layer.reveal_enemies
	var air_rings: bool = air_layer != null and air_layer.has_rings()
	var docked: PackedByteArray = unit_layer.docks.touched
	var ids: PackedInt32Array = snap.unit_id
	# The rigs stand where this frame's bars go when the unit layer has had its pass (row 283).
	var placed: bool = unit_layer._calm.placed(LifeClock.ms(snap, alpha), field)
	var hits: int = hit_ms.size()  # Asked once, not once a row.
	var any_chosen: bool = not chosen.is_empty()
	var kind_count: int = kinds.size()
	var kept: int = 0
	var projected: int = 0
	for row: int in count:
		var hit: int = hit_ms[row] if row < hits else UnitLayer.NEVER_HIT
		var selected: bool = ring_mask[row] != 0
		if not selected and any_chosen:
			selected = building_layer.is_selected(row)
		var type: int = types[row]
		var kind: int = kinds[type] if type >= 0 and type < kind_count else 0
		if not selected and air_rings and (kind & KIND_FLYER) != 0:
			selected = air_layer.is_ringed(ids[row])
		var building: bool = (kind & KIND_BUILDING) != 0
		# P890: a complete building under its max hp shows its bar all the time (a site's hp
		# rises as it is built, so a site keeps the selected-or-hit rule).
		var damaged: bool = building and sites[row] == 0 and hps[row] < max_hps[type]
		if not (selected or damaged or (hit >= 0 and hit >= recent_since)):
			continue
		var flyer: bool = (kind & KIND_FLYER) != 0
		var own: bool = owners[row] == local_player
		if building:
			if building_layer == null or not building_layer.is_shown(row):
				continue  # No layer to say, or the fog hides the footprint.
		elif flyer:
			if air_layer == null or not air_layer.is_shown(ids[row]):
				continue  # Selected or hit like a ground unit (ADR 0036 section 15), when drawn.
		elif not (all_shown or own or unit_layer.is_shown(row)) or not _drawn_rig(row):
			continue  # A rig the fog hides has no bar (ADR 0010 section 2), nor one under the dust.
		var bar: int = _bar_count
		var look: int = type * 2 + int(own)
		var hp: int = hps[row]
		var docks: bool = not building and not flyer and row < docked.size() and docked[row] != 0
		var x: int = cur_x[row]
		var y: int = cur_y[row]
		var rests: bool = x == prev_x[row] and y == prev_y[row] and not (flyer or docks)
		# The same type, side and hp at the same place in the plan: the same shapes, sizes, colours.
		var same: bool = bar < old_bars and _bar_first[bar] == _rects and _kept_look[bar] == look
		same = same and _kept_hp[bar] == hp
		if same and rests and _kept_x[bar] == x and _kept_y[bar] == y:
			_bars[bar] = row  # And at the same point: its rects are there still.
			_bar_count += 1
			_rects = _bar_first[bar + 1]
			kept += 1
			continue
		var klass: int = INFANTRY_CLASS if armours[type] == World.Armour.INFANTRY else 0
		if building:
			var last: int = CLASS_WIDTH_DP.size() - BUILDING_CLASS  # The largest footprint with a width.
			klass = BUILDING_CLASS - 1 + clampi(snap.type_foot_w[type], 1, last)
		var shape: int = (0 if own else CLASS_WIDTH_DP.size()) + klass
		var width: int = _shape_width[shape]
		var fill_end: int = fill_end_dp(hp, max_hps[type], width)
		var fill_color: Color = enemy_color if shape >= CLASS_WIDTH_DP.size() else own_color
		# The unit's ground point now, the way UnitLayer puts its rig (a building's is its
		# footprint centre), and the bar's top-left corner, a lift above the top of its frame.
		var rig: UnitRig = null
		if placed and not building and not flyer:
			rig = unit_layer.rig(row) as UnitRig
		var low: bool = rig != null and rig.lift == 0  # Else the sort pad is in its position.
		var place: Vector2 = rig.position if low else Vector2.ZERO
		if not low:
			projected += 1
			place = IsoProjection.ground_to_px(prev_x[row], prev_y[row]).lerp(
				IsoProjection.ground_to_px(x, y), alpha
			)
			if docks:
				place += unit_layer.docks.offset_px(row, place)  # A docked tanker's rig (P800).
		var left: float = place.x - 0.5 * width * unit
		if lifting and not flyer and not low:
			place.y -= field.lift_between(prev_x[row], prev_y[row], cur_x[row], cur_y[row], alpha)
		var lift: float = 0.0
		if flyer:
			lift = air_layer.bar_lift_px(row)
		elif same:
			lift = _kept_lift[bar]  # Its type's.
		else:
			lift = building_layer.bar_lift_px(row) if building else unit_layer.bar_lift_px(row)
		var top: float = place.y - lift - (GAP_DP + HEIGHT_DP) * unit
		if flyer and own and air_rings and air_layer.is_ringed(ids[row]):
			_plan_pips(snap, row, place.x, top, unit)
		_kept_look[bar] = look
		_kept_hp[bar] = hp
		_kept_x[bar] = x if rests else -1
		_kept_y[bar] = y
		_kept_lift[bar] = lift
		_bars[_bar_count] = row
		_bar_first[_bar_count] = _rects
		_bar_count += 1
		var rects: PackedInt32Array = _shapes[shape]
		for at: int in range(0, _shape_rects[shape] * SHAPE_STRIDE, SHAPE_STRIDE):
			var from: int = rects[at]
			var to: int = from + rects[at + 2]
			var is_fill: bool = rects[at + 4] == 1
			if is_fill:
				to = mini(to, fill_end)  # A fill rect is clipped to x < fill_end.
				if to <= from:
					continue
			var out: int = _rects * 4
			geometry[out] = left + from * unit
			geometry[out + 1] = top + rects[at + 1] * unit
			_rects += 1
			if same:
				continue
			geometry[out + 2] = (to - from) * unit
			geometry[out + 3] = rects[at + 3] * unit
			colors[_rects - 1] = fill_color if is_fill else edge_color
		for pct: int in lines:  # P207: 1 dp wide inside the edge, on the last fill column of a line.
			if pct <= 0 or pct >= 100:
				continue
			var col: int = fill_end_dp(pct, 100, width) - 1
			var tick: int = _rects * 4
			geometry[tick] = left + col * unit
			geometry[tick + 1] = top + EDGE_DP * unit
			_rects += 1
			if same:
				continue
			geometry[tick + 2] = unit
			geometry[tick + 3] = (HEIGHT_DP - 2 * EDGE_DP) * unit
			colors[_rects - 1] = tick_fill_color if col < fill_end else tick_track_color
	bars_kept += kept
	bars_projected += projected
	_bar_first[_bar_count] = _rects
	_plan_frames(snap, chosen, unit, local_player)
	_put_pips(unit)
	_plan_glyphs(snap, unit, local_player)


## Plans the ammo pips of selected aircraft row `row` of `snap`, centred on `centre_x` in a row
## whose bottom edge stands PIP_GAP_DP over `bar_top`. None for a type without a cap.
@warning_ignore("integer_division")
func _plan_pips(
	snap: MatchSnapshot, row: int, centre_x: float, bar_top: float, unit: float
) -> void:
	var cap: int = mini(ammo_cap(snap, row), MAX_PIPS)
	if cap <= 0:
		return
	var left: int = clampi(snap.ammo[row] if row < snap.ammo.size() else 0, 0, cap)
	if _pip_full.size() < _pips + cap:
		_pip_full.resize(_pips + cap + MAX_PIPS)
		_pip_at.resize(_pip_full.size() * 2)
	_pip_side = PIP_DP * unit
	var width: int = cap * PIP_DP + (cap - 1) * PIP_GAP_DP
	var x: float = centre_x - 0.5 * width * unit
	var y: float = bar_top - (PIP_GAP_DP + PIP_DP) * unit
	for shot: int in cap:
		_pip_at[_pips * 2] = x + shot * (PIP_DP + PIP_GAP_DP) * unit
		_pip_at[_pips * 2 + 1] = y
		_pip_full[_pips] = 1 if shot < left else 0
		_pips += 1


## Appends the rects of the pips `_plan_pips` placed to the plan, after the frames: each pip's dark
## edge, then its inside, white for a shot left and the bare track for a used one.
func _put_pips(unit: float) -> void:
	_pip_first = _rects
	if _colors.size() < _rects + 2 * _pips:
		_colors.resize(_rects + 2 * _pips)
		_geometry.resize(_colors.size() * 4)
	for index: int in _pips:
		var pip: Rect2 = pip_rect(index)
		_put(pip, edge_color)
		_put(pip.grow(-EDGE_DP * unit), pip_color if pip_full(index) else pip_track_color)


## Plans the glyphs: the power glyphs (`_plan_power_glyphs`), then the wrenches. `_marked` is
## cleared first: a row that holds a glyph is marked, so its wrench stands one glyph higher.
func _plan_glyphs(snap: MatchSnapshot, unit: float, local_player: int) -> void:
	if _marked.size() < snap.unit_id.size():
		_marked.resize(snap.unit_id.size())
	_marked.fill(0)
	glyph_visits += 2 * _glyph_rows.size()  # The blackouts and the wrenches.
	_plan_power_glyphs(snap, unit, local_player)
	_power_glyphs = _glyphs
	_plan_mend_glyphs(snap, unit, local_player)


## Plans the wrench of each own complete building whose repair switch is on, after the power glyphs.
## An enemy building's switch is not read. A building that wears a power glyph already gets its
## wrench one glyph higher.
func _plan_mend_glyphs(snap: MatchSnapshot, unit: float, local_player: int) -> void:
	if building_layer == null:
		return
	var rise: float = (GAP_DP + HEIGHT_DP + GLYPH_GAP_DP + GLYPH_DP) * unit
	var owners: PackedInt32Array = snap.owner
	var switches: PackedInt32Array = snap.cargo
	var types: PackedInt32Array = snap.type_index
	var pending: PackedInt32Array = snap.build_left
	var foot: PackedInt32Array = snap.type_foot_w
	var life: PackedInt32Array = snap.hp
	for row: int in _glyph_rows:
		if (
			owners[row] == local_player  # First: an enemy's switch is never read.
			and switches[row] == 1
			and foot[types[row]] > 0
			and pending[row] == 0
			and life[row] > 0
			and building_layer.is_shown(row)
		):
			_put_glyph(snap, row, rise, true)


## Plans the offline glyph of each shown building a blackout has switched off: its bottom edge
## stands GLYPH_GAP_DP over the top of the bar's place, so a bar and a glyph never overlap. While
## the local player uses more power than it makes (`power_used` over `power_made` of the snapshot),
## every own building that uses power (`PowerConsumers`) gets the low-power glyph at the same
## place, after the offline ones. A switched-off building uses none, so it never has both.
func _plan_power_glyphs(snap: MatchSnapshot, unit: float, local_player: int) -> void:
	_glyph_side = GLYPH_DP * unit
	_offline_glyphs = 0
	if building_layer == null:
		return
	var until: PackedInt32Array = snap.offline_until  # Aliased once: no property read per row.
	var tick: int = snap.tick
	var rise: float = (GAP_DP + HEIGHT_DP + GLYPH_GAP_DP + GLYPH_DP) * unit
	for row: int in _glyph_rows:
		if until[row] > tick and building_layer.is_shown(row):
			_put_glyph(snap, row, rise)
	_offline_glyphs = _glyphs
	var made: PackedInt32Array = snap.power_made
	var used: PackedInt32Array = snap.power_used
	if local_player < 0 or local_player >= mini(made.size(), used.size()):
		return
	if used[local_player] <= made[local_player] or not warn_low:
		return
	# Low power: every own defence, a complete building with a weapon that no blackout holds off,
	# holds its fire (`Combat.fire` reads no `type_power`), so it wears the offline glyph and joins
	# the offline group; every other consumer follows with the low-power glyph.
	var owners: PackedInt32Array = snap.owner
	var weapons: PackedInt32Array = snap.type_weapon
	var types: PackedInt32Array = snap.type_index
	var foot: PackedInt32Array = snap.type_foot_w
	var sites: PackedInt32Array = snap.build_left
	for row: int in _glyph_rows:
		var type: int = types[row]
		if (
			owners[row] == local_player
			and weapons[type] >= 0
			and foot[type] > 0
			and sites[row] == 0
			and until[row] <= tick
		):
			_put_glyph(snap, row, rise)
	_offline_glyphs = _glyphs
	glyph_visits += 2 * _glyph_rows.size()
	for row: int in _glyph_rows:
		if (
			owners[row] == local_player
			and weapons[types[row]] < 0
			and PowerConsumers.is_consumer(snap, row)
		):
			_put_glyph(snap, row, rise)


## Appends the glyph square of building `row`, `rise` over its footprint centre's ground point.
## With `stack` it stands one glyph higher when the row already holds a glyph.
func _put_glyph(snap: MatchSnapshot, row: int, rise: float, stack: bool = false) -> void:
	if _glyph_at.size() < _glyphs * 2 + 2:
		_glyph_at.resize(_glyph_at.size() + 16)
	var place: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
	place.y -= unit_layer.world_sort.relief.lift_at(snap.pos_x[row], snap.pos_y[row])
	var left: float = place.x - 0.5 * _glyph_side
	var top: float = place.y - building_layer.bar_lift_px(row) - rise
	if stack and _marked[row] == 1:  # Another glyph of this very building stands there.
		top -= _glyph_side + GLYPH_GAP_DP * _glyph_side / GLYPH_DP
	_marked[row] = 1
	_glyph_at[_glyphs * 2] = left
	_glyph_at[_glyphs * 2 + 1] = top
	_glyphs += 1


## Plans the frame of each selected building that is shown, after the bars.
func _plan_frames(
	snap: MatchSnapshot, chosen: PackedInt32Array, unit: float, local_player: int
) -> void:
	_frame_first = _rects
	for id: int in chosen:
		var row: int = snap.index_of(id)
		if row < 0 or not building_layer.is_shown(row):
			continue
		var box: Rect2 = building_layer.frame_box(row)
		var arm: float = minf(FRAME_ARM_DP * unit, 0.4 * minf(box.size.x, box.size.y))
		var color: Color = frame_color if snap.owner[row] == local_player else enemy_color
		var thick: float = FRAME_THICK_DP * unit
		for outline: int in 2:  # The dark outline of every arm first, then the arms.
			for arm_at: int in 8:  # Corner (top left, top right, ...) and its two arms.
				var corner: int = arm_at >> 1
				var way: Vector2 = Vector2(-1.0 if corner & 1 else 1.0, -1.0 if corner & 2 else 1.0)
				var from: Vector2 = Vector2(
					box.end.x if corner & 1 else box.position.x,
					box.end.y if corner & 2 else box.position.y
				)
				var along: Vector2 = Vector2(arm, thick) if arm_at & 1 == 0 else Vector2(thick, arm)
				var rect: Rect2 = Rect2(from, along * way).abs()
				if outline == 0:
					_put(rect.grow(EDGE_DP * unit), edge_color)
				else:
					_put(rect, color)
		_frames += 1


## Appends one rect to the plan.
func _put(rect: Rect2, color: Color) -> void:
	var out: int = _rects * 4
	_geometry[out] = rect.position.x
	_geometry[out + 1] = rect.position.y
	_geometry[out + 2] = rect.size.x
	_geometry[out + 3] = rect.size.y
	_colors[_rects] = color
	_rects += 1


func _draw() -> void:
	_drawn = 0
	_drawn_glyphs = 0
	sink.mark(PhaseMarks.BAR_DRAW)
	var geometry: PackedFloat32Array = _geometry  # The plan, without the calls of `rect_at`.
	var colors: PackedColorArray = _colors
	for index: int in _rects:
		var at: int = index * 4
		var rect: Rect2 = Rect2(geometry[at], geometry[at + 1], geometry[at + 2], geometry[at + 3])
		draw_rect(rect, colors[index])
		_drawn += 1
	for index: int in _glyphs:
		draw_texture_rect(glyph_texture(index), glyph_rect(index), false, glyph_tint(index))
		_drawn_glyphs += 1
	sink.mark(PhaseMarks.BAR_DRAWN)


# Whether the rig of unit row `row` is not hidden (an HQ vehicle hides under the dust of its set-up,
# P863; a rig that is not there yet counts as drawn).
func _drawn_rig(row: int) -> bool:
	var rig: Node2D = unit_layer.rig(row)
	return rig == null or rig.visible
