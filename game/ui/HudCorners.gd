class_name HudCorners
extends RefCounted
## Where every part of the corner HUD stands (ADR 0025 sections 2 and 14, plan row P119): one pure
## function of the safe rect, the orientation, the dp, the mirror flag and what shows, so the six
## sizes, the short screens and the turn are tested on crafted inputs, and a row that adds a part
## sets one `Shown` entry and reads one rect. `place` knows no node, no screen and no time.
## The frame is the safe rect's own: every size is in dp, the rect it returns is in base px, inside
## `safe`. Mirrored, every rect is flipped about the safe rect's middle (left-handed mode, Phase 5).
## Both orientations keep the corners (Michael, 2026-11-05): the group column under the pill at the
## left edge, BUILD in the bottom right corner (the strike button a gap above it), the command bar
## bottom left, as wide as its content and short of BUILD (sideways also the Ready chip).
## Drawer open: the landscape panel covers the right column (BUILD, the Ready chip, the strike
## button, the scope), the portrait sheet covers the bottom (BUILD, the bar) and the scope stays,
## and the group column stands above the sheet where all its buttons fit there; the pill
## stays in its corner (sideways it ends a gap short of the panel; Michael, 2026-11-05).
## The economy card and the full map are one unfold at a time (ADR 0025 section 1), and the card
## and the strike aim's row are not shown together either; a pinned full map does stay open
## through the aim (`_map` keeps it clear of the row and the pill). The card is a transient overlay
## (any next touch closes it): it stands right of the group column's first column (All army stays
## in reach, row 107), and it may cover the toast, further group columns and, on the short landscape
## screens, the command bar (its tallest content is about 220 dp, the room under the pill on the
## 800 x 304 dp screen is 224 dp).

const GAP_DP: float = 8.0
const PILL_DP: Vector2 = Vector2(200.0, 48.0)  ## The pill's least width and its height.
## 320 before the menu button (P124), which takes 52 dp of the pill (48 and its divider).
const PILL_MAX_DP: float = 372.0
## What the pill's clock and unit count (P618) may add past `PILL_MAX_DP`: two 24 dp glyphs, their
## gaps, "12:48" and "75/75" in the number face, where the top row keeps its other parts' room
## (`_readings_end`).
const READINGS_DP: float = 160.0
## A 48 dp square and a gap each side: the guide's folded tab (`GuideDock.tab_slot`), which the
## readings leave free at the end of the top row.
const TAB_KEEP_DP: float = 64.0
const SCOPE_DP: float = 56.0
const BUILD_DP: float = 64.0
const READY_DP: Vector2 = Vector2(112.0, 48.0)
## The bar's least width (the keys and a chip) and its TALL height: Stop above Clear is 2 x 48 dp
## and a gap, and 2 dp more keep the pixel rounding inside (P581). The tall bar stands while Stop
## shows or the orders wrap into a second row; `bar_height` gives the height in use.
const BAR_DP: Vector2 = Vector2(120.0, 106.0)
## The SHORT bar's height (units off, one row): a chip's 64 dp, the pre-P581 height, which also
## holds one 48 dp row.
const BAR_SHORT_DP: float = 64.0
const BAR_ROW_DP: float = 56.0  ## A third order row: a 48 dp button and the 8 dp gap (P299).
const GROUP_DP: float = 56.0
const REVEAL_DP: float = 48.0  ## The enemy sweep's badge (P235), a square.
const REVEAL_LINE_DP: Vector2 = Vector2(160.0, 220.0)  ## The warning line's least and most width.
const TOAST_H_DP: float = 48.0
const TOAST_W_DP: Vector2 = Vector2(280.0, 360.0)  ## At most, landscape then portrait.
## Least landscape width beside the pill: glyph 24, gap 6, padding and a title of about 14 letters
## ("UNITS UNDER ATTACK"); longer names are trimmed. Below it the toast stands under the top line.
const TOAST_LEAST_DP: float = 200.0
const MAP_HEAD_DP: float = 48.0
const MAP_BOX_LEAST_H_DP: float = 96.0
const MAP_BOX_DP: Vector2 = Vector2(240.0, 120.0)  ## At most; portrait 260 x 130.
const MAP_BOX_PORTRAIT_DP: Vector2 = Vector2(260.0, 130.0)
const CARD_W_DP: float = 280.0
const DRAWER_DP: Vector2 = Vector2(312.0, 420.0)  ## The landscape panel's width, least and most.
const DRAWER_SHARE: float = 0.4
## The close handle that stands left of the open side panel (BuildSidebar.CLOSE_DP), dp.
const CLOSE_DP: float = 48.0
const SHEET_SHARE: float = 0.5
const SHEET_LEAST_DP: float = 312.0
## Above the upright sheet's cards: the panel's 8 dp margin, the handle row (`CLOSE_DP`), the tabs
## (`BuildSidebar.TAB_DP`) and two 8 dp gaps; test_build_drawer pins it against the real layout.
const SHEET_CHROME_DP: float = 128.0
const SHEET_GAP_DP: float = 8.0  ## Between two rows of cards (`BuildSidebar.GAP_DP`).

const PILL: StringName = &"pill"
const SCOPE: StringName = &"scope"
const TOAST: StringName = &"toast"
const BUILD: StringName = &"build"
const READY: StringName = &"ready"
const STRIKE: StringName = &"strike"
const STRIKE_ROW: StringName = &"strike_row"  ## The check mark and the X, left of STRIKE.
const REVEAL: StringName = &"reveal"  ## The enemy sweep's badge, a gap above the right column.
const REVEAL_LINE: StringName = &"reveal_line"  ## Its warning line, left of the badge.
const BAR: StringName = &"bar"
const MAP: StringName = &"map"  ## The head and the box.
const MAP_HEAD: StringName = &"map_head"
const MAP_BOX: StringName = &"map_box"
const CARD: StringName = &"card"
const DRAWER: StringName = &"drawer"


## What shows and how wide the parts that size themselves are (dp). A part left out is not in the
## result. Defaults: nothing optional shows, the group column holds "All army" only.
class Shown:
	extends RefCounted

	var pill_width: float = 0.0  ## The pill's content width; 0 is its least.
	var menu_only: bool = false  ## No base (B37): the pill is its menu button, no wider.
	## The room the open full map leaves the pill in the top row (dp from the safe left; 0: no cap).
	## The pill narrows to it and its readings step out (P619a, Michael 2026-12-14).
	var pill_room: float = 0.0
	var bar: bool = false  ## The command bar (a selection, or the slot a mode keeps).
	var bar_width: float = 0.0  ## Content width; 0 is the least.
	var bar_tall: bool = true  ## The bar is `BAR_DP.y` high (else `BAR_SHORT_DP`).
	## The tall bar's order rows: 2, or 3 where 2 do not fit (P299); each more is `BAR_ROW_DP`.
	var bar_rows: int = 2
	var ready: bool = false  ## The Ready chip (until ADR 0026's UI row).
	var strike: bool = false  ## The strike button.
	var aim: bool = false  ## The strike aim's check mark and X.
	var reveal: bool = false  ## The enemy sweep's badge (P235).
	var reveal_line: bool = false  ## And its warning line, while the warning stands.
	var map: bool = false  ## The full map under the scope.
	var toast: bool = false
	var card: bool = false  ## The economy card.
	var card_height: float = 120.0
	var drawer: bool = false
	var groups: int = 1  ## Buttons in the group column: "All army", saved groups, "+".


## The result's key of group button `index`, 0 on top ("All army").
static func group_key(index: int) -> StringName:
	return StringName("group_%d" % index)


## The rect of every part that shows, in base px inside `safe`; `dp` is base px per dp.
static func place(
	safe: Rect2, portrait: bool, dp: float, mirror: bool, shown: Shown
) -> Dictionary[StringName, Rect2]:
	var w: float = safe.size.x / dp
	var h: float = safe.size.y / dp
	var out: Dictionary[StringName, Rect2] = {}  # In dp from the safe rect's top left, unmirrored.
	var open: Rect2 = _drawer(w, h, portrait) if shown.drawer else Rect2()
	var side: bool = shown.drawer and not portrait
	var sheet: bool = shown.drawer and portrait
	var bar_on: bool = shown.bar and not sheet
	var bar_h: float = bar_height(shown)
	# The right column, from the bottom up: BUILD (in the corner, bar or none, in both orientations;
	# Michael, 2026-11-05), the strike button.
	var build: Rect2 = Rect2(w - BUILD_DP, h - BUILD_DP, BUILD_DP, BUILD_DP)
	var strike: Rect2 = Rect2(
		w - StrikeButton.SIZE_DP,
		build.position.y - GAP_DP - StrikeButton.SIZE_DP,
		StrikeButton.SIZE_DP,
		StrikeButton.SIZE_DP
	)
	if shown.drawer:
		out[DRAWER] = open
	else:
		out[BUILD] = build
		if shown.ready:
			# Sideways it stands left of BUILD. Upright the bar needs the width beside BUILD, so it
			# stands in the right column, a gap above the strike button (or BUILD): nothing below
			# it moves (lead decision, 2026-11-05).
			if portrait:
				# The bar is taller than BUILD (Stop above Clear), so the chip clears its top too.
				var below: float = (
					strike.position.y if shown.strike else minf(build.position.y, h - bar_h)
				)
				out[READY] = Rect2(
					w - READY_DP.x, below - GAP_DP - READY_DP.y, READY_DP.x, READY_DP.y
				)
			else:
				out[READY] = Rect2(
					build.position.x - GAP_DP - READY_DP.x,
					build.position.y + (BUILD_DP - READY_DP.y) * 0.5,
					READY_DP.x,
					READY_DP.y
				)
		if shown.strike:
			out[STRIKE] = strike
			if shown.aim:
				var action: float = StrikeControls.ACTION_DP
				var row: Vector2 = Vector2(2.0 * action + StrikeControls.GAP_DP, action)
				out[STRIKE_ROW] = Rect2(
					strike.position.x - GAP_DP - row.x,
					strike.position.y + (StrikeButton.SIZE_DP - row.y) * 0.5,
					row.x,
					row.y
				)
	if not side:
		out[SCOPE] = Rect2(w - SCOPE_DP, 0.0, SCOPE_DP, SCOPE_DP)
	# The pill stays in its corner while the drawer is open (Michael, 2026-11-05): sideways it ends a
	# gap short of the panel, upright the sheet is below it.
	var edge: float = w - SCOPE_DP  # The pill ends a gap short.
	if side:
		edge = open.position.x
	var room: float = minf(PILL_MAX_DP, edge - GAP_DP)
	var least: float = shown.pill_width if shown.menu_only else PILL_DP.x
	var pill_w: float = minf(maxf(shown.pill_width, least), room)
	if not shown.menu_only and shown.pill_width > pill_w:
		pill_w = maxf(pill_w, _readings_end(shown.pill_width, edge, portrait, side))
	if shown.pill_room > 0.0:  # The open full map stands beside it in the top row (P619a).
		pill_w = minf(pill_w, shown.pill_room)
	out[PILL] = Rect2(0.0, 0.0, pill_w, PILL_DP.y)
	if bar_on:
		out[BAR] = _bar(w, h, portrait, shown, open, side)
	var column_end: float = 0.0  # Where the group column ends (0 for none), for the toast and the map.
	# The column stands under the pill in both orientations. Upright it leaves BUILD (and the Ready
	# chip) their width: that many columns. Under the open sheet it stands above it, if all fit.
	var columns: int = 1 << 20
	if portrait:
		var right: float = SCOPE_DP + GAP_DP  # Under the sheet the scope's width.
		if not sheet:
			right = maxf(BUILD_DP, READY_DP.x if shown.ready else 0.0) + GAP_DP
		columns = maxi(floori((w - right) / (GROUP_DP + GAP_DP)), 1)
	var held: int = _groups(out, h, shown, bar_on, columns, open.position.y if sheet else -1.0)
	for index: int in held:
		column_end = maxf(column_end, out[group_key(index)].end.x)
	if shown.card and not shown.drawer:
		out[CARD] = _card(w, shown, held)
	if shown.map and not shown.drawer:
		var row: Rect2 = out.get(STRIKE_ROW, Rect2())
		var next: Rect2 = strike if shown.strike else build
		next = out[READY] if out.has(READY) and portrait else next
		if bar_on and next.position.y > h - bar_h:  # The bar is taller than BUILD.
			next.position.y = h - bar_h
		_map(out, w, portrait, next, row, column_end, h - bar_h if bar_on else INF)
	if shown.reveal and not shown.drawer and not shown.map:
		_reveal(out, w, portrait, build, strike if shown.strike else Rect2(), shown, column_end)
	if shown.toast and not shown.map:
		out[TOAST] = _toast(w, portrait, out, open if side else Rect2(w, 0.0, 0.0, 0.0), column_end)
	var result: Dictionary[StringName, Rect2] = {}
	for key: StringName in out:
		var r: Rect2 = out[key]
		var x: float = w - r.position.x - r.size.x if mirror else r.position.x
		result[key] = Rect2(safe.position + Vector2(x, r.position.y) * dp, r.size * dp)
	return result


## The readings' room (P618): where a pill asks past `PILL_MAX_DP` (only its clock and count do), it
## may grow by up to `READINGS_DP` while the top row up to `edge` keeps what stands or may stand
## there: the guide tab's square (`TAB_KEEP_DP`), and sideways the attack toast's whole line
## (`TOAST_W_DP.x` and a gap; upright it stands under the scope) or, with the side panel open, the
## panel's close handle instead (the toast then has its own place under the top line). So the toast,
## the full map and the tab keep their rules and their room. Where the row is short the pill keeps
## its old width and drops the readings (`EconomyPill`). So the pill keeps its corner when the
## drawer opens (Michael, 2026-11-05): where the readings do not fit beside the open panel (about
## 915 dp wide sideways: 548 - 8 - 48 - 64 = 428 dp left, they need 453) they step out and the
## pill narrows, and they come back when the drawer closes (P618b).
static func _readings_end(wanted: float, edge: float, portrait: bool, side: bool) -> float:
	var keep: float = TAB_KEEP_DP
	if side:
		keep += CLOSE_DP
	elif not portrait:
		keep += TOAST_W_DP.x + GAP_DP
	return minf(minf(wanted, PILL_MAX_DP + READINGS_DP), edge - GAP_DP - keep)


## The enemy sweep's badge (P235): the right column's next part up, a gap above its topmost part
## (the Ready chip upright, else the strike button, else BUILD), right-aligned, 48 dp. Its warning
## line stands left of it on the same line, from a gap right of the group column (`column_end`) to a
## gap left of the badge, at most 220 dp; where fewer than 160 dp are left the line is left out and
## the badge alone shows. The full map and the drawer cover the column, so neither shows then.
static func _reveal(
	out: Dictionary[StringName, Rect2],
	w: float,
	portrait: bool,
	build: Rect2,
	strike: Rect2,
	shown: Shown,
	column_end: float
) -> void:
	var top: float = build.position.y
	if strike.size.x > 0.0:
		top = strike.position.y
	if portrait and out.has(READY):
		top = minf(top, out[READY].position.y)
	var badge: Rect2 = Rect2(w - REVEAL_DP, top - GAP_DP - REVEAL_DP, REVEAL_DP, REVEAL_DP)
	out[REVEAL] = badge
	if shown.reveal_line:
		var from: float = column_end + GAP_DP if column_end > 0.0 else 0.0
		var width: float = minf(REVEAL_LINE_DP.y, badge.position.x - GAP_DP - from)
		if width >= REVEAL_LINE_DP.x:
			out[REVEAL_LINE] = Rect2(
				badge.position.x - GAP_DP - width, badge.position.y, width, REVEAL_DP
			)


## The open drawer: the landscape panel at the right edge (40 % of the width, 312 to 420 dp), the
## portrait sheet at the bottom: half the height, at least `SHEET_LEAST_DP`, then the nearest whole
## number of card rows (the P266 follow-up, ADR 0025 section 5's note of 2026-12-15), at least one
## and no taller than the safe height, so no card stands cut at its foot with its name out of sight.
## The same on every tab: the rows are one caption line high (each faction's three upgrades, a line
## taller, are one row).
static func _drawer(w: float, h: float, portrait: bool) -> Rect2:
	if portrait:
		var half: float = minf(maxf(h * SHEET_SHARE, SHEET_LEAST_DP), h)
		var pitch: float = ItemTile.CARD_PORTRAIT_DP.y + SHEET_GAP_DP
		var rows: int = maxi(roundi((half - SHEET_CHROME_DP + SHEET_GAP_DP) / pitch), 1)
		while rows > 1 and SHEET_CHROME_DP + rows * pitch - SHEET_GAP_DP > h:
			rows -= 1
		var height: float = minf(SHEET_CHROME_DP + rows * pitch - SHEET_GAP_DP, h)
		return Rect2(0.0, h - height, w, height)
	var width: float = minf(clampf(w * DRAWER_SHARE, DRAWER_DP.x, DRAWER_DP.y), w)
	return Rect2(w - width, 0.0, width, h)


## The height of the bar in use: tall (`BAR_DP.y`, a row more for a third order row) or short
## (`BAR_SHORT_DP`).
static func bar_height(shown: Shown) -> float:
	if not shown.bar_tall:
		return BAR_SHORT_DP
	return BAR_DP.y + maxi(shown.bar_rows - 2, 0) * BAR_ROW_DP


## The command bar: bottom left, as wide as its content and no wider than the room beside BUILD
## (and, sideways, the Ready chip) or the open panel; the same upright (Michael, 2026-11-05), where
## the Ready chip stands in the right column instead.
static func _bar(
	w: float, h: float, portrait: bool, shown: Shown, open: Rect2, side: bool
) -> Rect2:
	# The bar (`bar_h` high) stands beside the right column, whose parts reach into its height:
	# BUILD, the strike button (72 dp, wider than BUILD) with its aim row, and sideways the Ready
	# chip left of BUILD (upright it stands above the bar).
	var bar_h: float = bar_height(shown)
	var taken: float = BUILD_DP
	if shown.strike:
		taken = maxf(taken, StrikeButton.SIZE_DP)
		if shown.aim:
			var row: float = 2.0 * StrikeControls.ACTION_DP + StrikeControls.GAP_DP
			taken = maxf(taken, StrikeButton.SIZE_DP + GAP_DP + row)
	if shown.ready and not portrait:
		taken = maxf(taken, BUILD_DP + GAP_DP + READY_DP.x)
	taken += GAP_DP
	var room: float = w - (open.size.x + GAP_DP if side else taken)
	return Rect2(0.0, h - bar_h, minf(maxf(shown.bar_width, BAR_DP.x), room), bar_h)


## The toast: portrait, under the pill, a gap under the scope's foot (the scope is 56 dp, the pill's
## line 48), from the start or right of the group column (`column_end`, which starts on that line);
## landscape, centred between the pill (or the safe edge) and the scope (or
## the open panel). Where that room is under `TOAST_LEAST_DP` (a wide pill beside the open panel on
## a narrow phone) the toast stands under the top line instead, as the portrait rule has it: from
## the start (right of the group column, which starts on that line), a gap under the scope's foot,
## no further right than the open panel or the safe edge. The pill stays in its corner with the
## drawer open, so the room is that of the closed drawer, up to the panel.
static func _toast(
	w: float, portrait: bool, placed: Dictionary[StringName, Rect2], open: Rect2, column_end: float
) -> Rect2:
	if portrait:
		var top: float = SCOPE_DP + GAP_DP
		var from: float = column_end + GAP_DP if column_end > 0.0 else 0.0
		return Rect2(from, top, minf(w - from, TOAST_W_DP.y), TOAST_H_DP)
	var left: float = 0.0
	if placed.has(PILL):
		left = placed[PILL].end.x + GAP_DP
	var edge: float = (open.position.x if open.size.x > 0.0 else w) - GAP_DP
	var right: float = edge if open.size.x > 0.0 else w - SCOPE_DP - GAP_DP
	if right - left < TOAST_LEAST_DP:
		var start: float = column_end + GAP_DP if column_end > 0.0 else 0.0
		var top: float = SCOPE_DP + GAP_DP
		# The open panel's close handle (a CLOSE_DP strip left of it) is a part: a gap short of it.
		var end: float = edge - (CLOSE_DP if open.size.x > 0.0 else 0.0)
		return Rect2(start, top, maxf(minf(TOAST_W_DP.x, end - start), 0.0), TOAST_H_DP)
	var width: float = minf(TOAST_W_DP.x, right - left)
	return Rect2(left + (right - left - width) * 0.5, 0.0, width, TOAST_H_DP)


## The full map: under the scope, right-aligned, when the room down to the right column's next part
## (upright the Ready chip, when it shows) holds the head and a box 96 dp high at least, its box
## narrowed (2:1) to stay a gap right of the group column (`column_end`); else left of the column,
## from the safe top.
## Left of the column, while the strike aim's row (`row`, empty when it does not show) stands in
## its way, the map ends a gap left of the row and narrows (the box stays 2:1, 192 dp wide at the
## least) to start a gap right of the pill and of the group column (`column_end`, 0 for none), the
## larger of the two: the pinned map and the aim meet only here. A bar showing (`bar_top`, its top
## edge; INF for none) keeps the pinned map a gap above it.
static func _map(
	out: Dictionary[StringName, Rect2],
	w: float,
	portrait: bool,
	next: Rect2,
	row: Rect2,
	column_end: float,
	bar_top: float
) -> void:
	var cap: Vector2 = MAP_BOX_PORTRAIT_DP if portrait else MAP_BOX_DP
	var top: float = SCOPE_DP + GAP_DP
	var box_h: float = minf(cap.y, next.position.y - GAP_DP - top - MAP_HEAD_DP)
	if column_end > 0.0:  # The box (2:1) ends a gap right of the group column.
		box_h = minf(box_h, (w - column_end - GAP_DP) * 0.5)
	var box: Rect2
	if box_h >= MAP_BOX_LEAST_H_DP:
		box = Rect2(w - 2.0 * box_h, top + MAP_HEAD_DP, 2.0 * box_h, box_h)
	else:
		var right: float = w - StrikeButton.SIZE_DP - GAP_DP
		var width: float = cap.x
		if row.size.x > 0.0 and row.position.y < MAP_HEAD_DP + cap.y + GAP_DP:
			right = row.position.x - GAP_DP
			var from: float = out[PILL].end.x + GAP_DP if out.has(PILL) else 0.0
			from = maxf(from, column_end + GAP_DP if column_end > 0.0 else 0.0)
			width = clampf(right - from, 2.0 * MAP_BOX_LEAST_H_DP, cap.x)
		# Pinned to the top it stays a gap short of the bar's top (the bar is taller than BUILD).
		width = minf(width, (bar_top - GAP_DP - MAP_HEAD_DP) * cap.x / cap.y)
		width = maxf(width, 2.0 * MAP_BOX_LEAST_H_DP)
		box = Rect2(right - width, MAP_HEAD_DP, width, width * cap.y / cap.x)
	out[MAP_HEAD] = Rect2(box.position.x, box.position.y - MAP_HEAD_DP, box.size.x, MAP_HEAD_DP)
	out[MAP_BOX] = box
	out[MAP] = out[MAP_HEAD].merge(box)


## The economy card under the pill, a gap right of the group column's first column, so "All army"
## stays in reach while it is open (row 107; a further column of groups may stay under it), and at
## the left edge when no column shows. On a screen too narrow for its 280 dp there it is narrower.
static func _card(w: float, shown: Shown, held: int) -> Rect2:
	var x: float = GROUP_DP + GAP_DP if held > 0 else 0.0
	return Rect2(x, PILL_DP.y + GAP_DP, minf(CARD_W_DP, w - x), shown.card_height)


## The group column at the left edge, under the pill in both orientations (Michael, 2026-11-05):
## 56 dp buttons from a gap under the pill's line, as many to a column as the room holds down to the
## bar (or the safe bottom), more columns to the right. Under the open portrait sheet (`sheet_top`
## >= 0) it stands above the sheet if every button fits there, else none shows (the return is 0).
## Returns how many buttons have a place.
static func _groups(
	out: Dictionary[StringName, Rect2],
	h: float,
	shown: Shown,
	bar_on: bool,
	columns: int,
	sheet_top: float
) -> int:
	var bottom: float = h - (bar_height(shown) + GAP_DP if bar_on else 0.0)
	if sheet_top >= 0.0:
		bottom = sheet_top - GAP_DP
	var top: float = minf(PILL_DP.y + GAP_DP, bottom - GROUP_DP)
	var step: float = GROUP_DP + GAP_DP
	var fit: int = floori((bottom - top + GAP_DP) / step)
	var count: int = shown.groups
	var per: int = maxi(fit, ceili(float(count) / columns))
	if sheet_top >= 0.0 and (top < PILL_DP.y + GAP_DP or per > fit):
		return 0
	for index: int in count:
		var column: int = index / per
		var row: int = index % per
		out[group_key(index)] = Rect2(column * step, top + row * step, GROUP_DP, GROUP_DP)
	return count
