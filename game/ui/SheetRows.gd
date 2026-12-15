class_name SheetRows
extends RefCounted
## The upright build sheet's height on whole rows of cards (the P266 follow-up, ADR 0025 section 5's
## note of 2026-12-15): `HudCorners` gives the sheet half the screen's height, at least
## `SHEET_LEAST_DP`, which on a 360 x 640 dp phone cut the second row of cards at the sheet's foot,
## names out of sight until a scroll. The sheet goes to the nearest whole number of rows of cards
## instead, at least one row and no higher than the safe rect; a tab of more rows still scrolls. The
## rows are one caption line high: the Research tab's cards are a line taller, but each faction has
## three upgrades, one row. Pure: no Node.


## `sheet` (base px, its foot on the safe rect's foot) moved to whole rows of cards: `chrome` is the
## height above the card list (base px), `dp_px` the base px per dp, `gap_dp` the grid's gap and
## `top` the safe rect's top, which the sheet never passes.
static func fit(sheet: Rect2, top: float, chrome: float, dp_px: float, gap_dp: float) -> Rect2:
	var gap: float = roundf(gap_dp * dp_px)
	var pitch: float = ceilf(ItemTile.CARD_PORTRAIT_DP.y * dp_px) + gap
	var rows: int = maxi(roundi((sheet.size.y - chrome + gap) / pitch), 1)
	while rows > 1 and chrome + rows * pitch - gap > sheet.end.y - top:
		rows -= 1
	var high: float = chrome + rows * pitch - gap
	return Rect2(sheet.position.x, sheet.end.y - high, sheet.size.x, high)
