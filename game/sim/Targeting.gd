class_name Targeting
extends RefCounted
## The TARGETING phase (ADR 0007 section 4 step 5, ADR 0009 sections 2 and 3). Two passes over the
## rows, in ascending id order: acquisition (and the `ATTACK` lock), then engagement. Together they
## write `target`, and for the rows that fight the order, its target, the goal and the navigation
## columns (below); they move nothing, fire nothing and write no other column. The shot at the
## target is `Combat.fire`'s (P42a).
##
## Acquisition (P41): every unit that is due picks the enemy it will shoot at and writes its id into
## `world.target` (0 = none). It reads `world.target_grid`, which the caller has rebuilt from this
## tick's positions (the GRIDS phase): `run` never rebuilds a grid.
##
## Vision (P46b, ADR 0010 section 1 "Users", ADR 0009 section 2): a unit acts only on enemies its
## player sees. An enemy is seen when the visible count of the cell holding it is above 0 in the
## player's block of `world.fog.visible` (`sees` is the rule; the loops inline it). A candidate
## that is not seen is not one, a held target that is not seen is not kept, and an `ATTACK` lock on
## an enemy that is not seen falls back to `ATTACK_MOVE` to its last seen position. A subject of
## owner 0 (an armed neutral: none ships) has no grid and sees every cell, so a neutral unit acts
## as it did before the fog rules (lead decision, P26y's design note).
##
## Engagement (P41b): a unit with a target in weapon range holds (`HOLD`, no movement intent); an
## attack-moving unit with a target out of range chases it (`CHASE`) while the line to it is clear,
## else it keeps the path of its order, so units use the gaps in the rock and never press into it;
## an `ATTACK` unit steers at its target by the order's own navigation (the goal is the target's
## position) and holds at range. A unit that loses its target (or its target steps out of range)
## resumes its path. See `_engage`. Hold position (P298): see the `stance` notes in `run` and
## `_engage`; tests/sim/test_stance.gd and tests/sim/native/test_targeting_lockstep_hold.gd.
##
## A leaving unit (ADR 0060 section 5, P794: `exit_left` above 0, still driving out of its
## producer's door) is a candidate and a target as any row, but no shooter: `run` writes its
## `target` 0 and goes on to the next row (no acquisition, no `ATTACK` lock, no fall-back), and
## `_engage` skips it (no HOLD or CHASE, no reset). Its `order`, `order_target`, `goal` and
## navigation columns stay as the command left them: an order given during the drive waits for the
## release (ADR 0060
## section 4), and an `ATTACK` order then locks on its first tick. A producer's `exit_left` is its
## gate timer, and a producer has no weapon and no speed, so nothing changes for it.
##
## `run` has a C++ twin, the TARGETING kernel (native/sim_kernels, core/targeting.cpp, ADR 0013
## section 5): it hands both passes to it when the World's mask has its bit, and a change to
## `run`, `_engage` or `Movement.reset_row` edits both and passes the kernel's tests. Keep it
## portable (integers only, the World's arrays aliased into typed locals before the loop, no
## allocation, rows and grid lists visited in a fixed order). Every number comes from the World's
## rule ints and type tables (data/); the constants below are structure, not balance. The vision
## rule is in both versions: the kernel reads the fog's `cols`, `rows`, `cells`, `player_count` and
## `visible` from the World (the TARGETING checked list).
##
## Range (core/targeting.h holds the full statement): positions within 10^9 milli-tiles and a
## reach below 2^31 keep every squared distance inside an int64 (the shipped ones are below 2^16
## and 2^14, so below 2^33), and `weapon * World.Armour.size() + armour` (4 armour classes per
## weapon) indexes `weapon_vs_armour`. The kernel wraps like this twin in a production build
## (-fwrapv) and aborts in the sanitizer build.

## The orders and navigation modes the phase reads and writes, as the World's ints.
const ATTACK_MOVE: int = World.Order.ATTACK_MOVE
const IDLE: int = World.Order.IDLE
const ATTACK: int = World.Order.ATTACK
const NONE: int = World.NavMode.NONE
const DIRECT: int = World.NavMode.DIRECT
const HOLD: int = World.NavMode.HOLD
const CHASE: int = World.NavMode.CHASE
## Same value as World.MILLI_PER_TILE: the side of a fog cell.
const TILE: int = World.MILLI_PER_TILE
## The `stance` column's hold position (`Command.STANCE` payload 1, ADR 0037 section 15).
const HOLD_STANCE: int = 1

## The acquisition pass: one pass over the rows in ascending id order, then `_engage`.
## - An `ATTACK` row locks its target (P41b): `target` is its `order_target` (but see "Fire on the
##   way" below) for as long as that unit exists, is an enemy and (P46b) stands in a cell the row's
##   player sees, wherever it stands, and the row's goal is the target's position as it stands at
##   the start of the tick (read before anyone moves, so the row order cannot matter). That holds
##   for a target that moves; a target of speed 0 leaves the goal as it is (P71b, ADR 0017 section
##   1): `Sim._apply_attack` wrote it, a building's approach point, which the lock must not
##   overwrite with the centre of the footprint (`type_speed` is in the kernel's checked list). When
##   the target is gone, or out of sight, the order becomes `ATTACK_MOVE` to the goal it left, which
##   is where the target last stood in sight: the row's `order_target` is cleared, and the row goes
##   on as an attack-moving row from this tick (in this same pass it scans if it is due on this
##   tick, else on its next due tick). The lock tests the sight on every tick, not on the row's
##   turn. ADR 0009 section 2. A target on a layer the row's weapon cannot hit (P238) breaks the
##   lock the same way; an unarmed type has no mask and locks any enemy. A held row (`stance` 1,
##   P298, ADR 0037 section 15) does not attack-move on: it goes IDLE where it stands (goal = its
##   position, navigation `NONE`), and then scans like any idle row, at weapon range, in this same
##   pass.
## - `MOVE` rows acquire nothing and drop a target they held, every tick (a moving unit does not
##   fire).
## - An `ATTACK_MOVE` or `IDLE` row with a weapon is due when
##   `(tick + stagger) % retarget_period_ticks` is 0 (a fifth of the rows each tick with the
##   shipped 5). Its reach is the type's acquire range when attack-moving and the weapon's range
##   when idle, or when held (`stance` 1).
## - A due row keeps its target while that unit still exists, is an enemy, is seen (P46b) and is a
##   candidate (below) within reach: no switching for a nearer or better one. Otherwise it scans.
##   The sight of a held target is tested on the row's turn, like its range, so a target that walks
##   out of sight stays held until the row's next turn (up to `retarget_period_ticks` - 1 ticks).
## - The scan looks at every row in the grid cells from `(pos - reach) / cell_milli` to
##   `(pos + reach) / cell_milli` on each axis (integer division truncating toward zero, clamped to
##   the grid, as the grid's own rebuild puts a point in a cell), itself excepted, and counts them
##   in `stats[TARGET_CANDIDATES]` (3 x 3 to 4 x 4 cells with the shipped ranges, fewer at an
##   edge). A candidate is an enemy (an owner that is neither the row's own nor 0) with
##   `min_range^2 <= d2 <= reach^2`, a damage percent above 0 against its armour and a layer its
##   weapon can hit (P238, ADR 0036 section 5: `weapon_targets & type_layer_bit` is not 0, tested
##   after the percent and before the sight; a held target must pass it too). The best has
##   the highest percent, then the smallest `d2`, then the lowest row (rows ascend with the id). The
##   grid is visited cell by cell, not in id order, so the id tie-break is explicit. No candidate
##   writes 0. A candidate must also be seen (P46b, above): the test comes last, after the damage
##   percent, and an enemy that is in reach but unseen counts in `stats[TARGET_CANDIDATES]` as any
##   row the scan looked at does.
## - Fire on the way (row 279, ADR 0009's note): an `ATTACK` row fires at others while its gun is
##   loaded again before the locked target can be in range: while that is farther off than weapon
##   range plus `type_speed` x `weapon_cooldown`, its longest drive during one reload. It scans on
##   its turn, at weapon range, by the rules of an idle row (guns first and the minimum range
##   included), and `target` is what it finds; with nothing in range, and until its first turn, it
##   is the locked target. `Combat.fire` shoots at it while the order goes on: `order_target`, the
##   goal and the navigation are the lock's, and `_engage` reads `order_target` for an `ATTACK` row,
##   so nothing on the way stops it. On the tick it comes nearer than that, the locked target is
##   back in `target`, so its first shot at it is never late (a target that drives towards it can
##   cost it a part of a reload). A type with ammo (`type_ammo` above 0) keeps the plain lock: a
##   bomber saves its bombs for the target. A held row (`stance` 1) fires on the way.
## - Guns first (row 270, ADR 0009's note): among buildings alone, one whose weapon can hit the
##   chooser's layer (a gun to this row: `weapon_targets & type_layer_bit`, read from the type
##   tables) comes before one that cannot. When the scan's best is a building that is no gun to the
##   row, the best gun building in reach with the same damage percent is taken instead (by `d2`,
##   then the lowest row). A gun out of weapon range counts only when the row's goal is within
##   weapon range of it, or when the row flies: a ground unit never chases a building (its own tiles
##   block the line), so it would stop firing at what it can hit and drive past; on its way to such
##   a goal it gets the gun. A mobile best is never replaced, so the order of units and buildings is
##   what it was. A row that holds a building that is no gun to it (its own pick: an `ATTACK` lock
##   does not come here) scans on its turn too, and lets go of it only for such a gun; else it keeps
##   it. A gun it holds is kept like any target as long as it counts (a row ordered elsewhere picks
##   afresh), so a row changes from a building to a gun and not back on the same order: no flipping.
##   The reach is not longer than before.
## - An empty map has no cells: the clear above still runs, and a due row that keeps no target
##   writes 0 (on its way: the locked target) without a scan. So does a grid with no rows of cells
##   or a cell side below 1 (P41n: the kernel cannot divide by the side, and `SpatialGrid.configure`
##   never makes such a grid).
## A type whose weapon index is negative or past the weapon tables is unarmed (a hand-built World
## may name a weapon it has no table for): it acquires nothing and never holds or chases, while an
## `ATTACK` command still accepts it (`Sim._own_rows` asks only for a weapon index of 0 or more), so
## such an `ATTACK` row locks its target and steers at it for good.
@warning_ignore("integer_division")
static func run(world: World) -> void:
	if ((world.native_phases >> SimProbe.Phase.TARGETING) & 1) == 1:
		world.kernels.targeting(world)
		return
	var grid: SpatialGrid = world.target_grid
	var cols: int = grid.cols
	var ids: PackedInt32Array = world.unit_id
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var goal_x: PackedInt32Array = world.goal_x
	var goal_y: PackedInt32Array = world.goal_y
	var orders: PackedInt32Array = world.order
	var order_targets: PackedInt32Array = world.order_target
	var targets: PackedInt32Array = world.target
	var stances: PackedInt32Array = world.stance
	var exits: PackedInt32Array = world.exit_left
	var stagger: PackedInt32Array = world.stagger
	var type_speed: PackedInt32Array = world.type_speed
	var type_armour: PackedInt32Array = world.type_armour
	var type_acquire: PackedInt32Array = world.type_acquire
	var type_weapon: PackedInt32Array = world.type_weapon
	var weapon_range: PackedInt32Array = world.weapon_range
	var weapon_min_range: PackedInt32Array = world.weapon_min_range
	var weapon_vs: PackedInt32Array = world.weapon_vs_armour
	var weapon_hits: PackedInt32Array = world.weapon_targets
	var layer_bit: PackedInt32Array = world.type_layer_bit
	var type_foot: PackedInt32Array = world.type_foot_w
	var type_class: PackedInt32Array = world.type_move_class
	var type_ammo: PackedInt32Array = world.type_ammo
	var weapon_cooldown: PackedInt32Array = world.weapon_cooldown
	var heads: PackedInt32Array = grid.head
	var links: PackedInt32Array = grid.next
	var lines: int = grid.rows
	var side: int = grid.cell_milli
	# A grid with no cells, no rows of them or a cell side below 1 (SpatialGrid.configure keeps it
	# at 1 or more) finds nobody: C++ could not divide by the side, and the scan would index a
	# cell that is not there.
	var cells: bool = cols >= 1 and lines >= 1 and side >= 1
	var weapons: int = weapon_range.size()
	var armour_classes: int = World.Armour.size()
	var tick: int = world.tick
	var period: int = maxi(world.retarget_period_ticks, 1)
	var count: int = ids.size()
	var looked: int = 0
	# The vision rule (see the top of the file). A fog whose sides do not make its cells (never
	# after configure(), the guard of FogUpdate.run) has no grid, so every cell is seen; `veil` is
	# the offset of the subject's block in `seen`, or -1 for a subject with no grid.
	var fog: FogGrid = world.fog
	var seen: PackedInt32Array = fog.visible
	var fog_cols: int = fog.cols
	var fog_lines: int = fog.rows
	var fog_cells: int = fog.cells
	var fog_players: int = fog.player_count
	var fog_w: int = fog_cols * TILE
	var fog_h: int = fog_lines * TILE
	var fogged: bool = (
		fog_cols >= 1
		and fog_lines >= 1
		and fog_cells % fog_cols == 0
		and fog_cells / fog_cols == fog_lines
	)
	for row: int in count:
		if exits[row] > 0:
			# A unit still leaving its door (ADR 0060 section 5) is no shooter: no target, no lock.
			targets[row] = 0
			continue
		var order: int = orders[row]
		var own: int = owners[row]
		var veil: int = -1
		if fogged and own >= 1 and own <= fog_players:
			veil = (own - 1) * fog_cells
		var way: int = 0  # The ordered target of a row that may fire at another on its way to it.
		if order == ATTACK:
			var locked: int = order_targets[row]
			var at: int = ids.bsearch(locked)
			var lock_weapon: int = type_weapon[types[row]]
			if (
				at < count
				and ids[at] == locked
				and owners[at] != own
				and owners[at] != 0
				and (
					lock_weapon < 0
					or lock_weapon >= weapons
					or (weapon_hits[lock_weapon] & layer_bit[types[at]]) != 0
				)
			):
				var in_sight: bool = veil < 0
				if not in_sight:
					# The cell by `FixedMath.centre_side` (a point on a tile border in the far half of the
					# map reads the tile before it), inlined over the aliased sizes.
					var fx: int = pos_x[at]
					var fy: int = pos_y[at]
					if fx % TILE == 0 and fx * 2 > fog_w:
						fx -= 1
					if fy % TILE == 0 and fy * 2 > fog_h:
						fy -= 1
					var lock_cell: int = (
						clampi(fy / TILE, 0, fog_lines - 1) * fog_cols
						+ clampi(fx / TILE, 0, fog_cols - 1)
					)
					in_sight = seen[veil + lock_cell] > 0
				if in_sight:
					if type_speed[types[at]] > 0:
						goal_x[row] = pos_x[at]
						goal_y[row] = pos_y[at]
					if (
						lock_weapon >= 0
						and lock_weapon < weapons
						and type_ammo[types[row]] <= 0
					):
						var lock_x: int = pos_x[at] - pos_x[row]
						var lock_y: int = pos_y[at] - pos_y[row]
						# Where it can be in range before a shot fired now is loaded again.
						var lock_reach: int = (
							weapon_range[lock_weapon]
							+ type_speed[types[row]] * weapon_cooldown[lock_weapon]
						)
						if lock_x * lock_x + lock_y * lock_y > lock_reach * lock_reach:
							way = locked
					if way == 0 or targets[row] == 0:
						targets[row] = locked
					if way == 0:
						continue
			if way == 0:
				order_targets[row] = 0
				targets[row] = 0
				if stances[row] == HOLD_STANCE:
					# Hold position (ADR 0037 section 15): a held ATTACK whose target is gone stops
					# where it stands, as STOP leaves a unit, instead of attack-moving on.
					orders[row] = IDLE
					order = IDLE
					goal_x[row] = pos_x[row]
					goal_y[row] = pos_y[row]
					Movement.reset_row(world, row, NONE)
				else:
					orders[row] = ATTACK_MOVE
					order = ATTACK_MOVE
		if order != ATTACK_MOVE and order != IDLE and way == 0:
			targets[row] = 0
			continue
		if (tick + stagger[row]) % period != 0:
			continue
		var type: int = types[row]
		var weapon: int = type_weapon[type]
		if weapon < 0 or weapon >= weapons:
			continue
		# An idle row, a held one (stance 1) or one on its way acquires at weapon range only.
		var reach: int = weapon_range[weapon]
		if order == ATTACK_MOVE and stances[row] != HOLD_STANCE:
			reach = type_acquire[type]
		var reach2: int = reach * reach
		var range2: int = weapon_range[weapon] * weapon_range[weapon]
		var min2: int = weapon_min_range[weapon] * weapon_min_range[weapon]
		var vs_base: int = weapon * armour_classes
		var hits: int = weapon_hits[weapon]
		var layer: int = layer_bit[type]
		var flies: bool = type_class[type] == World.MoveClass.AIR
		var x: int = pos_x[row]
		var y: int = pos_y[row]
		var held: int = targets[row]
		var kept_percent: int = 0  # Above 0: the held building is no gun and may give way to one.
		if held != 0:
			var at: int = ids.bsearch(held)
			if at < count and ids[at] == held and owners[at] != own and owners[at] != 0:
				var held_x: int = pos_x[at] - x
				var held_y: int = pos_y[at] - y
				var held_d2: int = held_x * held_x + held_y * held_y
				if (
					held_d2 <= reach2
					and held_d2 >= min2
					and weapon_vs[vs_base + type_armour[types[at]]] > 0
					and (hits & layer_bit[types[at]]) != 0
				):
					var held_seen: bool = veil < 0
					if not held_seen:
						# The cell by `FixedMath.centre_side` (a point on a tile border in the far half of the
						# map reads the tile before it), inlined over the aliased sizes.
						var fx: int = pos_x[at]
						var fy: int = pos_y[at]
						if fx % TILE == 0 and fx * 2 > fog_w:
							fx -= 1
						if fy % TILE == 0 and fy * 2 > fog_h:
							fy -= 1
						var held_cell: int = (
							clampi(fy / TILE, 0, fog_lines - 1) * fog_cols
							+ clampi(fx / TILE, 0, fog_cols - 1)
						)
						held_seen = seen[veil + held_cell] > 0
					if held_seen:
						var held_type: int = types[at]
						var held_gun: int = type_weapon[held_type]
						if not cells or type_foot[held_type] <= 0:
							continue
						if (
							held_gun >= 0
							and held_gun < weapons
							and (weapon_hits[held_gun] & layer) != 0
						):
							var ahead_x: int = pos_x[at] - goal_x[row]
							var ahead_y: int = pos_y[at] - goal_y[row]
							if (
								flies
								or held_d2 <= range2
								or ahead_x * ahead_x + ahead_y * ahead_y <= range2
							):
								continue
							# A gun it cannot hit and no longer drives to: it picks afresh.
						else:
							kept_percent = weapon_vs[vs_base + type_armour[held_type]]
		if not cells:
			targets[row] = way  # An empty map: no cells, so no candidate.
			continue
		var best: int = -1
		var best_percent: int = 0
		var best_d2: int = 0
		var gun: int = -1  # The best building with a weapon for this row's layer.
		var gun_percent: int = 0
		var gun_d2: int = 0
		# Clamped, so a point the grid put in an edge cell (outside the map) still finds that cell.
		var first_column: int = clampi((x - reach) / side, 0, cols - 1)
		var last_column: int = clampi((x + reach) / side, 0, cols - 1)
		var first_line: int = clampi((y - reach) / side, 0, lines - 1)
		var last_line: int = clampi((y + reach) / side, 0, lines - 1)
		for line: int in range(first_line, last_line + 1):
			for column: int in range(first_column, last_column + 1):
				var next: int = heads[line * cols + column]
				while next != -1:
					var other: int = next
					next = links[other]
					if other == row:
						continue
					looked += 1
					var other_owner: int = owners[other]
					if other_owner == own or other_owner == 0:
						continue
					var dx: int = pos_x[other] - x
					var dy: int = pos_y[other] - y
					var d2: int = dx * dx + dy * dy
					if d2 > reach2 or d2 < min2:
						continue
					var percent: int = weapon_vs[vs_base + type_armour[types[other]]]
					if percent <= 0 or (hits & layer_bit[types[other]]) == 0:
						continue
					if veil >= 0:
						# The cell by `FixedMath.centre_side` (a point on a tile border in the far half of the
						# map reads the tile before it), inlined over the aliased sizes.
						var fx: int = pos_x[other]
						var fy: int = pos_y[other]
						if fx % TILE == 0 and fx * 2 > fog_w:
							fx -= 1
						if fy % TILE == 0 and fy * 2 > fog_h:
							fy -= 1
						var other_cell: int = (
							clampi(fy / TILE, 0, fog_lines - 1) * fog_cols
							+ clampi(fx / TILE, 0, fog_cols - 1)
						)
						if seen[veil + other_cell] <= 0:
							continue
					if (
						percent > best_percent
						or (
							percent == best_percent
							and (d2 < best_d2 or (d2 == best_d2 and other < best))
						)
					):
						best = other
						best_percent = percent
						best_d2 = d2
					var other_type: int = types[other]
					if type_foot[other_type] <= 0:
						continue
					if d2 > range2 and not flies:  # Only one that the order's own goal can hit.
						var ahead_x: int = pos_x[other] - goal_x[row]
						var ahead_y: int = pos_y[other] - goal_y[row]
						if ahead_x * ahead_x + ahead_y * ahead_y > range2:
							continue
					var other_weapon: int = type_weapon[other_type]
					if (
						other_weapon >= 0
						and other_weapon < weapons
						and (weapon_hits[other_weapon] & layer) != 0
						and (
							percent > gun_percent
							or (
								percent == gun_percent
								and (d2 < gun_d2 or (d2 == gun_d2 and other < gun))
							)
						)
					):
						gun = other
						gun_percent = percent
						gun_d2 = d2
		if kept_percent > 0:
			if gun >= 0 and gun_percent >= kept_percent:
				targets[row] = ids[gun]
			continue  # No such gun in reach: the building it held.
		if gun >= 0 and gun_percent == best_percent and type_foot[types[best]] > 0:
			best = gun
		targets[row] = ids[best] if best >= 0 else way
	world.stats[World.Stat.TARGET_CANDIDATES] += looked
	_engage(world)


## Whether `player` sees the point (x, y), in milli-tiles (ADR 0010 section 1, "Users"): the visible
## count of the cell that holds it is above 0 in the player's block of the fog. The cell follows
## `World.cell_of` on the fog's own sides (a point off the map is in the nearest edge cell). A
## player with no grid (the neutral 0, or one past `player_count`) sees everything, and so does
## every player of a fog whose sides do not make its cells (`FogUpdate.run`'s guard; never after
## `configure()`). This is the reference of the rule at event cadence (`Sim._enemy_target`); the
## loops of `run` inline it, and the kernel mirrors it.
@warning_ignore("integer_division")
static func sees(world: World, player: int, x: int, y: int) -> bool:
	var fog: FogGrid = world.fog
	var cols: int = fog.cols
	var lines: int = fog.rows
	var cells: int = fog.cells
	if (
		player < 1
		or player > fog.player_count
		or cols < 1
		or lines < 1
		or cells % cols != 0
		or cells / cols != lines
	):
		return true
	var cell: int = (
		clampi(FixedMath.centre_side(y, lines * TILE) / TILE, 0, lines - 1) * cols
		+ clampi(FixedMath.centre_side(x, cols * TILE) / TILE, 0, cols - 1)
	)
	return fog.visible[(player - 1) * cells + cell] > 0


## The engagement pass (ADR 0009 section 3), after acquisition and on every tick: each row that has
## a target decides between holding, chasing and following the path of its order, from the positions
## at the start of the tick. It writes only through `Movement.reset_row`, at the moment a mode
## changes and on the `ATTACK` re-test below (which resets a `DIRECT` row to `DIRECT`, so the call
## has no `mode != new_mode` guard, and nor has the kernel's), and adds its line checks to
## `stats[LINE_CHECKS]` (one per `FixedMath.line_clear` call, after the loop, as
## `Movement._check_line` counts its own).
## - A target that is gone (the row held it from an earlier scan) counts as none: a unit that held
##   or chased resumes its path (`DIRECT`, line unchecked, no field; an idle unit goes back to
##   `NONE`). `target` itself is left for the next scan to replace.
## - A target in weapon range (`min_range^2 <= d2 <= range^2`) puts the unit in `HOLD`, whatever its
##   order: no intent, though separation still pushes it. An idle unit holds too. A target that is
##   out of range (it moved, or the unit was pushed) takes the unit out of `HOLD` again.
## - Out of range, an `ATTACK_MOVE` unit chases while the target is inside its acquire range (the
##   reach of ADR 0009 section 3) and the straight line to it is clear for its class: `CHASE`. With
##   a blocked line, or a target beyond reach, it keeps the path of its order (`DIRECT` or `FIELD`
##   to its goal) and holds when the target comes into range, so it uses the gaps in the rock and
##   never presses into it. The line is checked on the unit's line-check turn ((tick + stagger) %
##   `line_check_period_ticks`, so a crowd spreads its checks; `stagger` is its ordinal among its
##   owner's spawns, row 125), which is the tick it acquires a target when the two periods are
##   equal (5; the scan turn above is on the same `stagger`, row 132); the first clear line starts
##   the chase and the first blocked one ends it
##   (up to `line_check_period_ticks` ticks of `CHASE` with a blocked line).
## - An `ATTACK` unit never chases: its goal is its target's position (a building's approach
##   point, P71b), and the navigation of the order takes it to weapon range (`DIRECT` while the line
##   is clear, else a field keyed on the goal's tile, `Movement._rekey`). `Movement` checks a
##   `DIRECT` unit's line once, because a clear line stays clear on a static map, but this goal
##   walks, so on the unit's line-check turn a `DIRECT` unit whose line was marked clear tests the
##   line to its goal again, and a blocked line sends it back through `Movement.run`'s check
##   (unchecked `DIRECT`, so the same tick takes the field) instead of steering into the rock for
##   as long as the target stays behind it. A `FIELD` unit already checks its line each time it
##   enters a tile. Range and the hold still measure to the target's position.
## A held unit (`stance` 1, ADR 0037 section 15) acquires at weapon range on `ATTACK_MOVE`, never
## takes `CHASE`, and a held `ATTACK` whose target is gone goes IDLE where it stands (`run`).
## An idle unit never moves. A target inside `min_range` is not in range, and no unit backs away
## from it (no Phase 2 weapon has a minimum range). A type without a weapon table row is unarmed
## here as in `run`.
static func _engage(world: World) -> void:
	var ids: PackedInt32Array = world.unit_id
	var orders: PackedInt32Array = world.order
	var modes: PackedInt32Array = world.nav_mode
	var targets: PackedInt32Array = world.target
	var order_targets: PackedInt32Array = world.order_target
	var checked: PackedInt32Array = world.nav_cell
	var types: PackedInt32Array = world.type_index
	var classes: PackedInt32Array = world.type_move_class
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var goal_x: PackedInt32Array = world.goal_x
	var goal_y: PackedInt32Array = world.goal_y
	var stances: PackedInt32Array = world.stance
	var stagger: PackedInt32Array = world.stagger
	var exits: PackedInt32Array = world.exit_left
	var type_acquire: PackedInt32Array = world.type_acquire
	var type_weapon: PackedInt32Array = world.type_weapon
	var weapon_range: PackedInt32Array = world.weapon_range
	var weapon_min_range: PackedInt32Array = world.weapon_min_range
	var weapons: int = weapon_range.size()
	var count: int = ids.size()
	var tick: int = world.tick
	var period: int = maxi(world.line_check_period_ticks, 1)
	var checks: int = 0
	for row: int in count:
		if exits[row] > 0:
			continue  # A leaving unit writes no HOLD or CHASE (ADR 0060 section 5).
		var mode: int = modes[row]
		var order: int = orders[row]
		var held: int = targets[row]
		if order == ATTACK:  # It may fire at another on its way: the order alone steers it (row 279).
			held = order_targets[row]
		var at: int = -1
		if held != 0:
			at = ids.bsearch(held)
			if at >= count or ids[at] != held:
				at = -1
		if at < 0:
			if mode == HOLD or mode == CHASE:
				Movement.reset_row(world, row, NONE if order == IDLE else DIRECT)
			continue
		var type: int = types[row]
		var weapon: int = type_weapon[type]
		if weapon < 0 or weapon >= weapons:
			continue
		var x: int = pos_x[row]
		var y: int = pos_y[row]
		var dx: int = pos_x[at] - x
		var dy: int = pos_y[at] - y
		var d2: int = dx * dx + dy * dy
		var reach: int = weapon_range[weapon]
		var min_range: int = weapon_min_range[weapon]
		if d2 <= reach * reach and d2 >= min_range * min_range:
			if mode != HOLD:
				Movement.reset_row(world, row, HOLD)
			continue
		if mode == HOLD:
			mode = NONE if order == IDLE else DIRECT
			Movement.reset_row(world, row, mode)
		if (order != ATTACK_MOVE and order != ATTACK) or (tick + stagger[row]) % period != 0:
			continue
		if order == ATTACK:
			if mode == DIRECT and checked[row] >= 0:
				checks += 1
				if not FixedMath.line_clear(world, x, y, goal_x[row], goal_y[row], classes[type]):
					Movement.reset_row(world, row, DIRECT)
			continue
		if stances[row] == HOLD_STANCE:
			if mode == CHASE:  # Held while chasing: back to the path.
				Movement.reset_row(world, row, DIRECT)
			continue  # Hold position never chases: it walks on along its path.
		var clear: bool = false
		var acquire: int = type_acquire[type]
		if d2 <= acquire * acquire:
			checks += 1
			clear = FixedMath.line_clear(world, x, y, pos_x[at], pos_y[at], classes[type])
		if clear and mode != CHASE:
			Movement.reset_row(world, row, CHASE)
		elif not clear and mode == CHASE:
			Movement.reset_row(world, row, DIRECT)
	world.stats[World.Stat.LINE_CHECKS] += checks
