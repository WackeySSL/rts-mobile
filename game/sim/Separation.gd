class_name Separation
extends RefCounted
## The SEPARATION phase (ADR 0007 section 4 step 7, ADR 0008 section 4): every unit is pushed
## away from the units of its layer that it overlaps. `run` reads the positions, the type radii, the
## layer bits (`type_layer_bit`), the intents (a unit is "moving" when its intent is not 0) and
## `world.sep_grid`, which the caller has rebuilt from this tick's positions (the GRIDS phase,
## P39b): `run` never rebuilds a grid. It writes
## `push_x` and `push_y` of every row, 0 for a unit with no neighbour in reach, and adds the
## units it looked at to `stats[SEP_PAIRS]`. It moves nothing: `Movement.integrate` adds the
## push to the intent. The pushes are Jacobi style, all computed from the positions at the start
## of the tick, so the result does not depend on which unit comes first.
##
## `run` has a C++ twin, the SEPARATION kernel (native/sim_kernels, core/separation.cpp, ADR 0013
## section 5): it hands the phase to it when the World's mask has its bit, and a change to `run`
## edits both and passes the kernel's lockstep test. Keep it portable (integers only, the World's
## arrays aliased into typed locals before the loop, no allocation, rows and grid lists in
## ascending id order). Every tuning number comes from the World's rule ints (data/rules.tres);
## the constants below are structure, not balance.

## The 3x3 block of cells around a unit's own, scanned row by row.
const BLOCK_CELLS: int = 9
const BLOCK_SIDE: int = 3
## Shares are percent of a pair push.
const PERCENT: int = 100
## Two units in the same state (both moving or both not) split a pair push 50/50.
const EQUAL_SHARE: int = 50
## The 2 of the formula push `(dx, dy) * (R*R - d2) / (2 * R*R)`: structure, not balance.
const PAIR_DENOMINATOR: int = 2
## The centre of the map is at map_w / 2: a point is in the far half when `CENTRE_DIVISOR * x` is
## above `map_w` (`_lower`).
const CENTRE_DIVISOR: int = 2

## For each unit in id order, scans the 3x3 cells around its own, row by row, each cell's list
## in ascending id order. It looks at most at `separation_scan` other units of its layer and uses
## the first `separation_neighbours` that overlap (`d2 < R * R`, `R` the sum of the two radii). Only
## rows with the same `type_layer_bit` are neighbours (P240, ADR 0036 section 4): aircraft spread
## among themselves, drone squads among themselves, and neither pushes tanks. A row of another layer
## is skipped before it is looked at, so it counts toward neither `separation_scan` nor
## `SEP_PAIRS`: a stack of aircraft must not use up a tank's scan. The scan cap therefore bounds
## the looks only; the walk past rows of other layers is bounded by the rows of the 3x3 block and is
## not counted (perf_air, P253, measures it).
##
## The pair push is sqrt-free: `(dx, dy) * (R*R - d2) / (2 * R*R)`, truncated toward zero per
## axis, with (dx, dy) from the other unit to this one. It is weak when the units nearly
## coincide, so a pair closer than `C = R / separation_coincident_divisor`
## (`d2 * divisor^2 < R*R`) gets the fixed push `min(C, separation_push_max)` instead, on each
## axis where dx or dy is not 0, signed away from the other unit. A pair on exactly the same
## point gets it along x only, the "lower" unit towards -x; on a transpose map (T108) a point below
## the main diagonal (`y > x`) takes the y axis instead, the lower unit towards -y: a transpose maps
## the one pair onto the other, so the two seats' stacks then split as mirror images. Which unit is
## lower is `_lower`'s (row 145, ADR 0008 note 2026-12-09): the per-owner `stagger`, not the row,
## and on a half-turn map turned over in the far half, so that the two seats' stacks split as half
## turns of each other. At `d = C` the formula takes over, with a larger push.
##
## A pair push is split between the two units: each takes its own share of it while it scans
## the other. Units in the same state take 50% each; an idle unit next to a moving one takes
## `separation_idle_share` percent and the moving one the rest, so moving units shoulder through
## idle ones. Each share is truncated toward zero. A unit's summed push is clamped to
## `separation_push_max` per axis. Each unit sums its own neighbours, so the caps can leave the
## two sides of a pair unequal.
##
## Range (decided in P39n, which records it and clamps nothing; core/separation.h holds the full
## statement): `d2` is below `R*R` at a hit, at most 10^6 (every radius is at most 500), so
## `d2 * divisor * divisor` stays below 2^63 while `R * divisor` is at most 3,037,000,499, a
## divisor up to about 3 million (the rule is 4). The `maxi(divisor, 1)` guard stays. The C++
## kernel wraps like this twin in a production build (-fwrapv) and aborts in the sanitizer build.
@warning_ignore("integer_division")
static func run(world: World) -> void:
	if ((world.native_phases >> SimProbe.Phase.SEPARATION) & 1) == 1:
		world.kernels.separation(world)
		return
	var types: PackedInt32Array = world.type_index
	var radii: PackedInt32Array = world.type_radius
	var layers: PackedInt32Array = world.type_layer_bit
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var intent_x: PackedInt32Array = world.intent_x
	var intent_y: PackedInt32Array = world.intent_y
	var push_x: PackedInt32Array = world.push_x
	var push_y: PackedInt32Array = world.push_y
	var grid: SpatialGrid = world.sep_grid
	var heads: PackedInt32Array = grid.head
	var links: PackedInt32Array = grid.next
	var cols: int = grid.cols
	var lines: int = grid.rows
	var side: int = grid.cell_milli
	var count: int = world.unit_id.size()
	var scan_cap: int = world.separation_scan
	var hit_cap: int = world.separation_neighbours
	var idle_share: int = clampi(world.separation_idle_share, 0, PERCENT)
	var divisor: int = maxi(world.separation_coincident_divisor, 1)
	var transpose: bool = world.map_symmetry == MapRelief.SYM_TRANSPOSE
	var push_max: int = maxi(world.separation_push_max, 0)
	var flip: bool = world.map_w > 0 and world.map_symmetry == MapRelief.SYM_HALF_TURN
	var pairs: int = 0
	push_x.fill(0)
	push_y.fill(0)
	# No cells (an empty map): the clamps below would get swapped bounds, which C++ must not do.
	# A cell side below 1 (configure() keeps it at 1 or more) would divide by zero.
	if cols == 0 or side < 1:
		return
	for row: int in count:
		var x: int = pos_x[row]
		var y: int = pos_y[row]
		var radius: int = radii[types[row]]
		var layer: int = layers[types[row]]
		var moving: bool = intent_x[row] != 0 or intent_y[row] != 0
		var column: int = clampi(x / side, 0, cols - 1)
		var line: int = clampi(y / side, 0, lines - 1)
		var sum_x: int = 0
		var sum_y: int = 0
		var looked: int = 0
		var hits: int = 0
		var block: int = 0
		# The inner loop enforces the caps; testing them here as well only skips the cells left.
		while block < BLOCK_CELLS and looked < scan_cap and hits < hit_cap:
			var scan_column: int = column + block % BLOCK_SIDE - 1
			var scan_line: int = line + block / BLOCK_SIDE - 1
			block += 1
			if scan_column < 0 or scan_column >= cols or scan_line < 0 or scan_line >= lines:
				continue
			var next: int = heads[scan_line * cols + scan_column]
			while next != -1 and looked < scan_cap and hits < hit_cap:
				var other: int = next
				next = links[other]
				# Per layer (P240, ADR 0036 section 4): a row of another layer is no pair, so it is not
				# looked at, counted or pushed by.
				if other == row or layers[types[other]] != layer:
					continue
				looked += 1
				var dx: int = x - pos_x[other]
				var dy: int = y - pos_y[other]
				var d2: int = dx * dx + dy * dy
				var reach: int = radius + radii[types[other]]
				var reach2: int = reach * reach
				if d2 >= reach2:
					continue
				hits += 1
				var pair_x: int = 0
				var pair_y: int = 0
				if d2 * divisor * divisor < reach2:
					var fixed_push: int = mini(reach / divisor, push_max)
					if d2 == 0:
						# On a transpose map a point below the main diagonal splits along y: the
						# mirror image of the same pair above it (T108).
						var split_y: bool = transpose and y > x
						var toward: int = (
							-fixed_push
							if _lower(world, row, other, x, y, flip, split_y)
							else fixed_push
						)
						if split_y:
							pair_y = toward
						else:
							pair_x = toward
					else:
						pair_x = fixed_push * signi(dx)
						pair_y = fixed_push * signi(dy)
				else:
					var weight: int = reach2 - d2
					pair_x = dx * weight / (PAIR_DENOMINATOR * reach2)
					pair_y = dy * weight / (PAIR_DENOMINATOR * reach2)
				var share: int = EQUAL_SHARE
				var other_moving: bool = intent_x[other] != 0 or intent_y[other] != 0
				if moving != other_moving:
					share = PERCENT - idle_share if moving else idle_share
				sum_x += pair_x * share / PERCENT
				sum_y += pair_y * share / PERCENT
		pairs += looked
		push_x[row] = clampi(sum_x, -push_max, push_max)
		push_y[row] = clampi(sum_y, -push_max, push_max)
	world.stats[World.Stat.SEP_PAIRS] += pairs


## Which of two units on exactly the same point is "lower" (goes to -x, or -y on a transpose map).
## The key is the per-owner `stagger` (row 145, ADR 0008 note 2026-12-09), which mirror partners
## share, not the row, whose order is the same in both seats. On a half-turn map (`flip`) the
## answer is turned over in the far half of the map (`2x > W`, ties by `2y > H`), so a half turn
## of the map maps "lower to -x" onto "lower to +x". Equal staggers (two owners) fall to the lower
## owner, and then to the lower row. On a half-turn map the owner comparison takes no flip (an
## owner's unit is pushed the same way at a point and at its half turn); on a transpose map it is
## turned over when the pair splits along y (`split_y`), because the transpose swaps the owners'
## seats and the axis together. Neutral under the two symmetries the game has (half turn,
## transpose), not in general; a point that is its own mirror (the centre, the diagonal) has no
## neutral answer and is simply deterministic. The centre is `map_w` and `map_h` over
## `CENTRE_DIVISOR`, the extent Harvest and the mirror use.
static func _lower(
	world: World, row: int, other: int, x: int, y: int, flip: bool, split_y: bool
) -> bool:
	var mine: int = world.stagger[row]
	var theirs: int = world.stagger[other]
	if mine != theirs:
		var lower: bool = mine < theirs
		if flip:
			var wide: int = world.map_w
			var high: int = world.map_h
			var twice_x: int = x * CENTRE_DIVISOR
			if twice_x > wide or (twice_x == wide and y * CENTRE_DIVISOR > high):
				lower = not lower
		return lower
	if world.owner[row] != world.owner[other]:
		return (world.owner[row] < world.owner[other]) != split_y
	return row < other
