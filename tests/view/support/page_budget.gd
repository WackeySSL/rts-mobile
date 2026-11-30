class_name PageBudget
extends RefCounted
## The one budget the page tests share (plan 2026-11-29-atlas-budget, P743): the sorted page of a
## match bakes at most `ROWS` rows at bake scale 1.0 (7/8 of the 4096 px page, ADR 0027 section 4,
## ADR 0036 section 15), and another pair of team triads may move a page by up to
## `OTHER_TRIADS_ROWS` (`test_iso_atlas_budget.gd`'s OTHER_TRIADS_PX), so a pin is checked with that
## much room.

const ROWS: int = 3584
const OTHER_TRIADS_ROWS: int = 40
