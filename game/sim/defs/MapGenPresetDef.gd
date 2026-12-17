class_name MapGenPresetDef
extends Resource
## One landscape type's numbers for the map generator (ADR 0055 section 12): sizes, symmetry, the
## noise, the landforms, the ramp mix (amendment R8) and the cell-visit budget. Loaded by the caller
## and passed in; the generator holds no number of its own. P694 adds the feature fields.

## The landscape type's id, the catalog id it keeps (`kestrel_flats`, `map_2`, `map_3`), and its
## title for the menus.
@export var id: StringName = &""
@export var title: String = ""
## The map sizes in tiles (the map is square): small, medium, large.
@export var sizes: PackedInt32Array = PackedInt32Array([48, 56, 64])
## `MapRelief.SYM_HALF_TURN` (0) or `SYM_TRANSPOSE` (1).
@export_enum("half_turn", "transpose") var symmetry: int = 1
## Tiles between two lattice points of the value noise: the bigger, the broader the blobs.
@export var noise_step: int = 8
## The noise is 0..1000; a cell at or above this is a blob cell.
@export var threshold: int = 520
## Majority passes over the blob mask, before one opening and one closing.
@export var smooth_passes: int = 2
## The most cell visits one generation may make (ADR 0055 section 12: 3 M on 64 x 64, re-rolls
## included).
@export var visit_budget: int = 3000000
## Lakes: a cell whose noise is below this is water (0 = no lakes).
@export var lake_level: int = 0
## The river along the symmetry axis: its half width in diagonal steps, and how much the noise
## may add (0 = no river).
@export var river_half: int = 0
@export var river_wobble: int = 0
## Raised corners: a quarter disc of this radius in tiles at each axis corner (0 = none), its
## radius wobbling by the noise up to `corner_wobble` more tiles (P694c).
@export var corner_raise: int = 0
@export var corner_wobble: int = 0
## Ridges: how many, and how many steps each walks (a strip two cells wide).
@export var ridge_count: int = 0
@export var ridge_length: int = 0
## The two start corners keep this many tiles of low dry ground.
@export var start_clear: int = 12
## A plateau of at least this many cells gets two ramps, else one; the least Manhattan distance
## between two ramps of a plateau.
@export var ramp_two_cells: int = 120
@export var ramp_spacing: int = 8
## The most cells of an edge the generator straightens at a chosen corner wrap (R8, plan risk 2).
@export var ramp_fix: int = 8
## The ramp mix (ADR 0055 amendment R8). Cells climbed by every ramp and corner.
@export var ramp_depth: int = 2
## The narrow and the wide band of a straight ramp's width, in cells.
@export var ramp_narrow_min: int = 2
@export var ramp_narrow_max: int = 3
@export var ramp_wide_min: int = 5
@export var ramp_wide_max: int = 6
## Percent of straight ramps drawn from the wide band, and of sites that become corner wraps.
@export var ramp_wide_percent: int = 20
@export var ramp_corner_percent: int = 15
## A corner's arm length (the corner square included), and which corners may be made: bit 1 n,
## 2 e, 4 w, 8 s.
@export var ramp_corner_arm_min: int = 3
@export var ramp_corner_arm_max: int = 5
@export var ramp_corner_climbs: int = 15

## Features and validation (P694). Re-rolls before the fallback recipe; the start tile's inset from
## its corner and the reach of the buildable square round it (`2 * reach + 1` tiles wide).
@export var attempts_max: int = 10
## The natural-outline numbers (P694c), `data/mapgen/outline.tres`; none = no outline pass.
@export var outline: MapOutlineDef = null
@export var start_inset: int = 3
@export var build_reach: int = 2
## River crossings: bridges and fords (`bridge_width` rows or columns, `crossing_gap` apart).
@export var bridge_count: int = 0
@export var ford_count: int = 0
@export var bridge_width: int = 3
@export var crossing_gap: int = 6
## Row 247: diagonal steps from the map centre, along the river, in which no ground is raised,
## one per size in `sizes` order (row 251: larger maps reach further, so their bridges can lie
## further out); empty, or 0 for a size, is none. Both banks stay low there.
@export var crossing_yards: PackedInt32Array = PackedInt32Array()
## Cells of open bank the yard keeps low on each side of the river's widest reach (row 251).
@export var crossing_yard_bank: int = 2
## Whether the bridges take the fitting band farthest from the centre (row 251), else any.
@export var bridges_outward: bool = false
## Ore fields per seat: safe ones within `ore_safe_dist` of its start (ground distance, 10 per
## tile), contested ones out to `ore_far_dist`; each field is `ore_w` by `ore_h` tiles.
@export var ore_safe: int = 2
@export var ore_contested: int = 1
@export var ore_w: int = 3
@export var ore_h: int = 3
@export var ore_safe_dist: int = 260
## The first safe field of each seat lies within this ground distance of its start (P697c): near
## enough that a refinery beside the Headquarters reaches it, as on the authored maps.
@export var ore_home_dist: int = 100
@export var ore_far_dist: int = 520
@export var ore_tries: int = 100
## Woods clusters (a square of `wood_reach` each way, `wood_draws` cells tried) and hamlets (2 to
## 5 houses by default).
@export var wood_clusters: int = 3
@export var wood_reach: int = 3
@export var wood_draws: int = 28
@export var hamlet_count: int = 2
@export var hamlet_min: int = 2
@export var hamlet_max: int = 5


## One text per problem, empty when the preset is usable. Runs at load time (`# alloc-ok`).
func problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if id == &"":
		out.append("preset has no id")
	if sizes.is_empty():
		out.append("preset has no sizes")
	for size: int in sizes:
		if size < 8 or size > 128:
			out.append("size %d is outside 8..128" % size)  # alloc-ok
	if symmetry < 0 or symmetry > 1:
		out.append("symmetry is neither half_turn nor transpose")
	if noise_step < 2 or noise_step > 64:
		out.append("noise_step is outside 2..64")
	if threshold < 1 or threshold > 999:
		out.append("threshold is outside 1..999")
	if smooth_passes < 0 or smooth_passes > 8:
		out.append("smooth_passes is outside 0..8")
	if visit_budget < 1:
		out.append("visit_budget is below 1")
	out.append_array(_landform_problems())
	out.append_array(_ramp_problems())
	out.append_array(_feature_problems())
	if outline != null:
		out.append_array(outline.problems())
	return out


func _landform_problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var spans: Dictionary[String, Vector3i] = {
		"lake_level": Vector3i(lake_level, 0, 400),
		"river_half": Vector3i(river_half, 0, 6),
		"river_wobble": Vector3i(river_wobble, 0, 6),
		"corner_raise": Vector3i(corner_raise, 0, 24),
		"corner_wobble": Vector3i(corner_wobble, 0, 8),
		"ridge_count": Vector3i(ridge_count, 0, 8),
		"ridge_length": Vector3i(ridge_length, 0, 48),
		"start_clear": Vector3i(start_clear, 0, 24),
		"ramp_two_cells": Vector3i(ramp_two_cells, 1, 4096),
		"ramp_spacing": Vector3i(ramp_spacing, 0, 32),
		"ramp_fix": Vector3i(ramp_fix, 0, 24),
		"ramp_wide_percent": Vector3i(ramp_wide_percent, 0, 100),
		"ramp_corner_percent": Vector3i(ramp_corner_percent, 0, 100),
		"ramp_corner_climbs": Vector3i(ramp_corner_climbs, 0, 15),
	}
	for key: String in spans:
		var span: Vector3i = spans[key]
		if span.x < span.y or span.x > span.z:
			out.append("%s is outside %d..%d" % [key, span.y, span.z])  # alloc-ok
	return out


## The ramp mix against the rules' bounds (RulesDef's defaults equal data/rules.tres).
func _ramp_problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var rule: RulesDef = RulesDef.new()
	if ramp_depth < rule.ramp_corner_depth_min or ramp_depth > rule.ramp_length_max:
		out.append("ramp_depth is outside the rules' corner depth and length")
	if ramp_narrow_min < rule.ramp_width_min or ramp_narrow_min > ramp_narrow_max:
		out.append("the narrow band is not within the rules' width bounds")
	if ramp_wide_min <= ramp_narrow_max or ramp_wide_min > ramp_wide_max:
		out.append("the wide band does not follow the narrow band")
	if ramp_wide_max > rule.ramp_width_max:
		out.append("ramp_wide_max is above the rules' ramp_width_max")
	var arm_least: int = maxi(rule.ramp_width_min, ramp_depth + 1)
	if ramp_corner_arm_min < arm_least or ramp_corner_arm_min > ramp_corner_arm_max:
		out.append("the corner arm band starts below the least arm")
	if ramp_corner_arm_max > rule.ramp_width_max:
		out.append("ramp_corner_arm_max is above the rules' ramp_width_max")
	if ramp_corner_percent > 0 and ramp_corner_climbs == 0:
		out.append("corner ramps are wanted but no corner may climb")
	return out


func _feature_problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var spans: Dictionary[String, Vector3i] = {
		"attempts_max": Vector3i(attempts_max, 1, 32),
		"start_inset": Vector3i(start_inset, build_reach + 1, 8),
		"build_reach": Vector3i(build_reach, 1, 4),
		"bridge_width": Vector3i(bridge_width, 2, 4),
		"crossing_yard_bank": Vector3i(crossing_yard_bank, 0, 16),
		"ore_w": Vector3i(ore_w, 1, 6),
		"ore_h": Vector3i(ore_h, 1, 6),
		"ore_home_dist": Vector3i(ore_home_dist, 10, ore_safe_dist),
		"ore_far_dist": Vector3i(ore_far_dist, ore_safe_dist, 4000),
		"ore_tries": Vector3i(ore_tries, 1, 400),
		"wood_reach": Vector3i(wood_reach, 1, 8),
		"hamlet_min": Vector3i(hamlet_min, 2, 5),
		"hamlet_max": Vector3i(hamlet_max, hamlet_min, 5),
	}
	for key: String in spans:
		var span: Vector3i = spans[key]
		if span.x < span.y or span.x > span.z:
			out.append("%s is outside %d..%d" % [key, span.y, span.z])  # alloc-ok
	if not crossing_yards.is_empty() and crossing_yards.size() != sizes.size():
		out.append("crossing_yards does not give one yard per size")
	for yard: int in crossing_yards:
		if yard < 0 or yard > 32:
			out.append("a crossing yard is outside 0..32")  # alloc-ok
	return out


## The crossing yard of a map `size` tiles wide (`crossing_yards`); 0 for none.
func yard_for(size: int) -> int:
	var at: int = sizes.find(size)
	return crossing_yards[at] if at >= 0 and at < crossing_yards.size() else 0
