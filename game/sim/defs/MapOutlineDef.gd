class_name MapOutlineDef
extends Resource
## The numbers of the natural-outline pass (ADR 0055 amendment P694c, rules O1-O6): how many
## sweeps, how deep a corner is cut, how often a break bumps out, the boundary list cap and the
## thresholds the pass and the quality suite hold. `data/mapgen/outline.tres`; the presets
## reference it. Loaded by the caller; `MapOutline` holds no number of its own.

## Sweeps of the pass, and the corner cut depth (1 cuts the corner cell, 2 a 3-cell staircase).
@export var passes: int = 2
@export var round: int = 2
## Share, per mille, of run and staircase breaks that bump out rather than notch in.
@export var bump_permille: int = 400
## The boundary list cap, which bounds the pass's cost.
@export var cells_max: int = 1200
## O1: the longest straight run of outline edges. O2: the longest staircase.
@export var run_max: int = 5
@export var stair_max: int = 6
## O3: a turn is square when both legs are at least this long; at most this many per mille of a
## map's turns. O4: at most this many square turns on a blob of `blob_cells` cells or more.
@export var square_leg: int = 2
@export var square_permille_max: int = 100
@export var square_per_blob_max: int = 1
@export var blob_cells: int = 12
## The rock pocket growth: sweeps, the most cells it adds to a map, and how far from a start or an
## ore cell it keeps clear.
@export var grow_sweeps: int = 4
@export var grow_cells_max: int = 400
@export var grow_clear: int = 2
## The share, per mille, of a map's woods cells rock growth may cover.
@export var grow_woods_permille_max: int = 1000
## Row 154: the most cells of a pocket (and its mirror) `MapPockets` fills with plateau, woods or
## water instead of rock; a larger one (a whole region no start reaches) stays rock.
@export var pocket_cells_max: int = 400
## Row 155: the most cells of a pocket (mirror half included, counted as `pocket_cells_max` is) that
## may rise whole; a larger one may only raise its rim (the cells beside the plateau).
@export var raise_cells_max: int = 40
## O5: turns per 1000 outline edges, least, on a blob of `blob_cells` cells or more.
@export var turn_permille_min: int = 300


## One text per problem, empty when the numbers are usable. Load time (`# alloc-ok`).
func problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var spans: Dictionary[String, Vector3i] = {
		"passes": Vector3i(passes, 1, 6),
		"round": Vector3i(round, 1, 3),
		"bump_permille": Vector3i(bump_permille, 0, 1000),
		"cells_max": Vector3i(cells_max, 1, 4000),
		"run_max": Vector3i(run_max, 3, 12),
		"stair_max": Vector3i(stair_max, 3, 12),
		"square_leg": Vector3i(square_leg, round, 6),
		"square_permille_max": Vector3i(square_permille_max, 0, 1000),
		"square_per_blob_max": Vector3i(square_per_blob_max, 0, 4),
		"blob_cells": Vector3i(blob_cells, 4, 400),
		"turn_permille_min": Vector3i(turn_permille_min, 0, 1000),
		"grow_sweeps": Vector3i(grow_sweeps, 0, 8),
		"grow_cells_max": Vector3i(grow_cells_max, 0, 4000),
		"grow_clear": Vector3i(grow_clear, 1, 6),
		"grow_woods_permille_max": Vector3i(grow_woods_permille_max, 0, 1000),
		"pocket_cells_max": Vector3i(pocket_cells_max, 0, 4000),
		"raise_cells_max": Vector3i(raise_cells_max, 0, 4000),
	}
	for key: String in spans:
		var span: Vector3i = spans[key]
		if span.x < span.y or span.x > span.z:
			out.append("%s is outside %d..%d" % [key, span.y, span.z])  # alloc-ok
	return out
