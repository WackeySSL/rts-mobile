// The rules of the FOG kernel (ADR 0013 sections 1 and 2, plan P46n): FogUpdate.run, which moves the sight disc of every
// row whose player has its turn, and FogGrid.stamp, the disc stamp it is made of, over views of the arrays the kernel
// borrowed. Row by row in ascending order: a row whose cell differs from `fog_cell` stamps the disc of its new cell first
// and unstamps the old one after it (ADR 0010 section 1's status note of 2026-10-13), so only the cells that really flip
// are listed. A stamp adds its delta to the visible count of every cell of the mask's disc inside the map, marks the cells
// it leaves visible as explored, lists a cell that flips once per update (a fixed block of the flat `dirty` array, with a
// byte `listed` per player and cell; a cell that finds its block full sets the "full" flag and is not marked) and grows the
// player's version by one if any cell flipped. Plain C++17, no Godot header, no float. Rule values come in through `Rules`
// and the grid's own columns, read from the World by the bind layer.
// Twin: game/sim/FogUpdate.gd (run, _covered) and game/sim/FogGrid.gd (stamp), in the twin's row order, so that the full
// state matches after every call. FogUpdate.begin, World.remove_dead's unstamp and World.prepare's initial stamp stay
// GDScript (REMOVE and PREPARE are not ported phases): they call FogGrid.stamp, which therefore stays the reference.
// Tests: tests/sim/test_fog.gd, test_fog_edges.gd and test_fog_grid.gd under both implementations (the last through
// tests/sim/support/fog_stamper.gd, as there is no test-only bound entry) and tests/sim/native/test_fog_kernel.gd (the names,
// the in-place writes, the guards and the range); lockstep (P46n2, the 900-tick arena runs and the crafted cases):
// tests/sim/native/test_fog_lockstep.gd, test_fog_lockstep_cases.gd, test_fog_lockstep_random.gd and test_fog_lockstep_blackout.gd (the vision cut, P573). MIT.
//
// Range. The pass is exact in int64 while `tick - player + 1` and `tick + 1` (the blackout stamp, computed on every call) stay inside int64 (a match counter, a few million at the
// most), and while the sides of the grid make its cells (configure() does): the sizes of the arrays are checked against
// `player_count * cells`, not against `cols * rows`, so a grid that says otherwise is no fog at all (see usable()) and no
// index can overflow. The mask tables are as add_mask() builds them: a radius and half-widths below 2^31 (an int32 element).
// A position outside the map gives the nearest edge cell, as World.cell_of does. Past the range the production build wraps
// like the twin (-fwrapv), so the two still agree; the sanitizer build, which has no -fwrapv, aborts.
#pragma once

#include <cstdint>

#include "array_view.h"

namespace fog {

// World.fog as the stamp and the update write it (FogGrid): the sizes, the per-player blocks and the mask tables. `visible`,
// `explored` and `listed` hold `player_count` blocks of `cells` entries, at (player - 1) * cells + cell; `version`,
// `dirty_count` and `dirty_full` hold one entry per player; `dirty` holds `player_count` blocks of `dirty_capacity` cells.
// A mask is `mask_start[mask]` (where its rows start in `mask_half`), `mask_radius[mask]` (rows above and below its centre)
// and one half-width in tiles per row, from dy = -radius down.
// The largest `sight_up_tiles` the stamp squares: floor(sqrt(INT64_MAX)), so the square never overflows. A larger reach sees the
// same (every cell of a disc is far nearer); FogGrid.UP_TILES_MAX is its twin.
constexpr int64_t UP_TILES_MAX = 3037000499;

struct Grid {
	int64_t cols = 0, rows = 0, cells = 0, player_count = 0, dirty_capacity = 0;
	// `raised`: how many cells are HIGH or CLIFF (0 = a flat map, the old walk). `height`: the level per cell, `mask_flies`: 1 per
	// mask of a flying type (ADR 0055 section 4, P682; FogGrid.height, mask_flies and raised).
	int64_t raised = 0;
	// `sight_up_tiles`: how far a viewer on a LOW cell sees HIGH and CLIFF cells, in tiles (FogGrid.sight_up_tiles, RulesDef.sight_up_tiles).
	int64_t sight_up_tiles = 0;
	ArrayView<const uint8_t> height, mask_flies;
	ArrayView<int32_t> visible, dirty, dirty_count, dirty_full, version;
	ArrayView<uint8_t> explored, listed;
	ArrayView<const int32_t> mask_start, mask_radius, mask_half;
};

// The per-row columns of the World that the update reads or writes (World.ROW_ARRAYS): the owner (0 = none), the type index,
// the position in milli-tiles, `offline_until` (the tick a blacked-out building comes back, 0 = on; ADR 0047 section 2) and
// `fog_cell`, the cell last stamped (-1 = none). `count` is the number of rows.
struct Rows {
	int64_t count = 0;
	ArrayView<const int32_t> owner, type_index, pos_x, pos_y, offline_until;
	ArrayView<int32_t> fog_cell;
};

// The ints of the World that the update reads: the tick, the cadence (data/rules.tres, used as the twin uses it: a period
// below 1 is 1), the id of the pad mask, `type_sight.size()`, and the vision cut (`blackout_sight_cut`, ADR 0047 section 2: 1 =
// a row whose `offline_until` is above `tick + 1` has no disc, so its wanted cell is -1). A type index past the pad takes the pad
// mask (sight 0).
struct Rules {
	int64_t tick = 0, fog_period_ticks = 0, pad_mask = 0, blackout_sight_cut = 0;
};

// FogGrid.stamp: `delta` (+1 stamps, -1 unstamps) to the visible count of every cell of the mask's disc centred on `cell`,
// clipped to the map, in `player`'s block. `cell` must be in the map, `player` in 1..player_count and `mask` a mask of the
// grid; an index outside an array reads 0 and writes nothing (ArrayView), so a call that breaks this corrupts nothing.
// Sight rule (ADR 0055 section 4, P682): with `raised` above 0, a viewer on a LOW cell whose mask does not fly leaves every
// HIGH and CLIFF cell of the disc alone (no count, no explored byte, no flip) unless it lies within `sight_up_tiles` of the viewer
// (dx^2 + dy^2 <= tiles^2; amendment of 2026-12-16); any other viewer stamps all of it. The walk is
// the same, so `covered` does not change.
void stamp(Grid &grid, int64_t player, int64_t cell, int64_t mask, int64_t delta);

// FogUpdate.run: the rows of the players whose turn it is move their disc from `fog_cell` to the cell of their position
// (a row not stamped yet, -1, only stamps; a row cut while blacked out wants -1 and only unstamps). Returns the cells those stamps cover, clipped to the map, which the caller adds
// to stats[FOG_CELLS]. A grid with no cells, or sides that do not make its cells, does nothing and returns 0.
int64_t run(Grid &grid, Rows &rows, const Rules &rules);

} // namespace fog
