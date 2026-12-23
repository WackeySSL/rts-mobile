// The rules of the TARGETING kernel (ADR 0013 sections 1 and 2, plan P41n, P46b): Targeting.run and Targeting._engage over views of the
// arrays the kernel borrowed, two passes over the rows in ascending id order. Acquisition: an ATTACK row locks its target (or
// falls back to ATTACK_MOVE (to IDLE where it stands, for a held row, below) when that unit is gone or out of its player's sight; the lock writes the row's goal from the target's
// position only when the target's type has a speed above 0, so a building keeps the approach point that Sim._apply_attack gave
// it, P71b, ADR 0017 section 1), a MOVE row drops its target, and a due
// ATTACK_MOVE or IDLE row keeps its target or scans the cells of the targeting grid around it for the best enemy that its
// player sees (the highest damage percent, then the smaller squared distance, then the lower row). Engagement: a unit with a
// target in weapon range holds, an attack-moving unit chases a target inside its acquire range while the line to it is clear,
// an ATTACK unit re-tests the line to its goal on its line-check turn, and a unit whose target is gone resumes the path of its order. Every
// mode change goes through reset_row (Movement.reset_row), which writes the six navigation columns and nothing else; the
// engagement pass also calls it on the ATTACK re-test, which resets a DIRECT row to DIRECT, and acquisition calls it for the held
// fallback below. Plain C++17, no Godot header, no
// float. Rule values come in through `Rules`, `Types`, `Weapons`, the grid and the fog, read from the World by the bind layer.
// The grid is the one the GDScript rebuild wrote this tick (SpatialGrid, `head` per cell and `next` per row): the pass never
// rebuilds it.
// Layers (P238, ADR 0036 section 5): a weapon may hit a row when `weapon_targets & type_layer_bit` is not 0. The test comes in the
// scan after the damage percent and before the sight, on a held target beside its percent, and in the ATTACK lock, where a lock on
// a row the weapon cannot hit falls back to ATTACK_MOVE like an unseen one; an unarmed type has no mask and locks any enemy.
// Hold position (P298, ADR 0037 section 15): a row whose `stance` is 1 acquires on ATTACK_MOVE at its weapon range (an idle row
// does already), never takes CHASE (a row that was chasing goes back to DIRECT in the engagement pass) and, when its ATTACK
// lock breaks (the target is gone, unseen or on a layer the weapon cannot hit), goes IDLE where it stands (the goal is its
// position, the navigation state NONE, `order_target` and `target` 0) instead of attack-moving on. Any other stance value
// counts as normal. `stance` is read in acquisition (the fallback and the reach) and in engagement (the chase test) only.
// Leaving rows (P794, ADR 0060 section 5): a row whose `exit_left` is above 0 is no shooter. Acquisition writes its `target` 0
// and moves on (no lock, no scan, no fall-back) and engagement skips it (no HOLD or CHASE, no reset_row); it stays a candidate
// of every other row's scan. Its order, `order_target`, goal and navigation columns are left as they are.
// Fire on the way (row 279): an ATTACK row whose locked target is farther off than weapon range plus `type_speed` x
// `weapon_cooldown` (its gun is loaded again before the target can be in range) scans on its turn like an idle row, at weapon range, and `target` is what it finds, else the locked target; Combat.fire shoots at it while the order goes on. The goal
// and the navigation stay the lock's and engagement reads `order_target` for an ATTACK row. A type with ammo (`type_ammo` above 0)
// keeps the plain lock.
// Guns first (row 270): of the buildings in reach (`type_foot_w` above 0), one whose weapon can hit the chooser's layer comes
// before one that cannot. When the scan's best is a building that cannot, the best building that can, at the same percent, is
// taken instead; a mobile best is never replaced. A gun out of weapon range counts only when the row's goal is within weapon range
// of it (no ground unit chases a building, whose tiles block the line, so it would stop firing and drive past; an aircraft does);
// a held gun that fails that test is let go of and the row scans afresh. A row that holds a building that cannot shoot at it scans on its turn and
// lets go of it for such a gun only; a gun it holds is kept like any target, so a row never changes back while it is in reach.
// Twin: game/sim/Targeting.gd (run, sees, _engage) and game/sim/Movement.gd (reset_row), in the twin's row order, so that the
// full state matches after every call. Tests: tests/sim/test_targeting*.gd and test_engagement*.gd under both implementations,
// tests/sim/test_fog_rules.gd (the vision rule), tests/sim/native/test_targeting_kernel.gd (the names, the in-place writes, the
// guards and the range), the crafted cases in test_targeting_kernel_cases.gd (exact-distance ties, every state of the
// engagement pass, unarmed types, seeded random states), test_targeting_kernel_indexes.gd (the type, weapon and row indexes
// told apart) and test_targeting_kernel_lines.gd (line_clear); the lockstep of P41n2 (the 900-tick arena, random waves, the
// controls_test seeds, changed rules, the cadences, the weapon roster, 64 x 64 maps, the empty grid, ties on a lattice,
// fallbacks and seeded random states): tests/sim/native/test_targeting_lockstep.gd, _rules.gd and _cases.gd; the vision rule of
// P46b on fogs that configure() never makes, the fog's player count and a layout other than the map's: _fog.gd; aircraft rows and every weapon mask (P238, ADR 0036 section 5): tests/sim/test_target_layers.gd under both
// implementations and tests/sim/native/test_targeting_lockstep_layers.gd; hold position (P298): tests/sim/test_stance.gd and
// tests/sim/native/test_targeting_lockstep_hold.gd. MIT.
//
// Range. The pass is exact in int64 while the positions and goals stay within 10^9 milli-tiles of the origin in both axes (a million
// tiles; a map is a few hundred), so that d2 = dx*dx + dy*dy of any two units stays below 2^63 (at most 8 * 10^18), and while
// a reach, an acquire range or a minimum range is below 2^31 (an int32 element, whose square is below 2^62), and while
// a weapon range plus `type_speed` x `weapon_cooldown` stays below 3 * 10^9 (row 279; the shipped sums are below 2 * 10^4), and while
// `tick + id` and `tick + stagger` stays below 2^63 (the tick is a match counter, a few million at the most). The vision rule adds no product that
// can overflow: a fog whose sides do not make its cells (`cols * rows == cells`, tested by division, as FogUpdate.run and
// the FOG kernel test it) is no fog at all and every cell is seen, and a player's block is `(owner - 1) * cells` only for an
// owner in 1..player_count, where the size of `visible` (`player_count * cells`, checked on entry) bounds it. Past the range the
// production build wraps like the twin (-fwrapv), so the two still agree, on a meaningless answer; the sanitizer build, which
// has no -fwrapv, aborts. `weapon * 4 + armour` indexes the percents, four armour classes a weapon; an index outside the
// table reads 0 (no damage), where the twin would stop with a script error.
#pragma once

#include <cstdint>

#include "array_view.h"

namespace targeting {

// The per-row columns of the World that the pass reads or writes (World.ROW_ARRAYS). A row is an index in ascending id
// order, and every column has one entry per row.
struct Rows {
	ArrayView<const int32_t> unit_id, owner, type_index, pos_x, pos_y, stance, stagger, exit_left;
	ArrayView<int32_t> goal_x, goal_y, order, order_target, target, nav_mode, nav_cell, field, nav_next, best_dist, stall;
	ArrayView<int32_t> field_best, field_stall, field_near; // the field yield (P697f), reset with the rest
};

// The per-type tables (World.type_*): the speed (a target of speed 0 keeps the goal an ATTACK gave the row: P71b), the armour
// class, the acquire range, the weapon index (negative for none), the movement class and the layer bit (World.Layer: 1 ground,
// 2 air, 4 low air; P238) the footprint's width in tiles (above 0 for a building; row 270) and the ammo (above 0 for a bomber; row 279).
struct Types {
	ArrayView<const int32_t> speed, armour, acquire, weapon, move_class, layer_bit, foot, ammo;
};

// The weapon tables (World.weapon_*): the range and minimum range per weapon, and four percents per weapon, one for each
// armour class, and the layer mask of each weapon (`targets`: it may hit a row when `targets & layer_bit` is not 0; P238, ADR 0036
// section 5).
struct Weapons {
	ArrayView<const int32_t> range, min_range, vs_armour, targets, cooldown; // cooldown: the reload in ticks (row 279)
};

// World.target_grid as the pass reads it: cells per row and rows of cells, the side of a cell in milli-tiles, `head` per cell
// (the lowest row in it, -1 for none) and `next` per row (the next higher row in the same cell, -1 at the end). A grid with
// no cells, or a cell side below 1, is an empty map: the pass finds nobody.
struct Grid {
	int64_t cols = 0, rows = 0, cell_milli = 0;
	ArrayView<const int32_t> head, next;
};

// The map FixedMath.line_clear reads: the World's size in tiles and its `move_cost`.
struct Map {
	int64_t cols = 0, rows = 0;
	ArrayView<const uint8_t> move_cost;
};

// World.fog (FogGrid) as the vision rule reads it (P46b): the sides of the grid, the player count and `visible`, the number
// of sight discs covering each cell, `player_count` blocks of `cells` entries at (player - 1) * cells + cell. A fog whose sides
// do not make its cells, or an owner outside 1..player_count (the neutral 0), has no grid: every cell is seen.
struct Fog {
	int64_t cols = 0, rows = 0, cells = 0, player_count = 0;
	ArrayView<const int32_t> visible;
};

// The ints of the World that the pass reads: the tick and the two cadences (data/rules.tres), used as the twin uses them
// (a period below 1 is 1).
struct Rules {
	int64_t tick = 0, retarget_period_ticks = 0, line_check_period_ticks = 0;
};

// What the caller adds to `stats`.
struct Counts {
	int64_t candidates = 0; // stats[TARGET_CANDIDATES]: the rows the scans looked at
	int64_t line_checks = 0; // stats[LINE_CHECKS]: the line_clear calls of the engagement pass
};

// Targeting.run: acquisition, then engagement.
Counts run(const Rows &rows, const Types &types, const Weapons &weapons, const Grid &grid, const Map &map, const Fog &fog, const Rules &rules);

} // namespace targeting
