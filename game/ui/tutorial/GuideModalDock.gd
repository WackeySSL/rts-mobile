class_name GuideModalDock
extends RefCounted
## The dock over a modal (row 113, ADR 0048 section 1): where the guide card stands when its target
## is in a modal such as the pause menu. Split out of `CoachMark`; static functions of what they
## are handed, so they hold nothing and the mark keeps its own state (`_opaque`, `_stood_in`).


## What `dock_over_modal` says besides the rect: the card stands over the modal's own text (no
## free room found), so its plate stays opaque.
class Plate:
	extends RefCounted
	var opaque: bool = false


## The modal (a ModalFrame, as the pause menu is) that holds the target, else null.
static func modal_of(node: Node) -> Node:
	while node != null and not node is ModalFrame:
		node = node.get_parent()
	return node


## The dock the card stands in over a modal: the free room `free_dock` finds (row 113), else
## `dock`, cut over a modal so the card ends 8 dp before the first of
## the modal's buttons that reach into it, while the cut keeps room for the card (NS20: the pause
## menu's RESUME stands under the dock's scope-side corner sideways). The tab always takes touches
## and the prompt would run into the button's word, so the card stays off the menu where it can;
## where the cut has no room it stands in the whole dock, see-through over the button. `modal` is
## the modal that holds the target (null: none, or the target is not in one); `plate.opaque` is
## set for the caller.
static func dock_over_modal(
	plate: Plate,
	modal: Node,
	roomy: bool,
	dock: Rect2,
	safe_rect: Rect2,
	view: Vector2,
	dp: float,
	mirror: bool,
	settings: GuideSettingsDef,
	fit: GuideCardFit,
	visible_rect: Callable,
	ad_band: Callable
) -> Rect2:
	plate.opaque = modal != null
	if modal == null or not roomy:
		return dock
	var free: Rect2 = free_dock(
		modal, safe_rect, view, dp, mirror, settings, fit, visible_rect, ad_band
	)
	if free.has_area():
		plate.opaque = false  # Nothing of the menu lies under the card: it keeps its look.
		return free
	var gap: float = 8.0 * dp
	var start: float = dock.position.x
	var end: float = dock.end.x
	var band: Rect2 = dock.grow(gap)
	for node: Node in modal.find_children("*", "BaseButton", true, false):
		var button: Control = node as Control
		var box: Rect2 = button.get_global_rect()
		if not button.is_visible_in_tree() or not band.intersects(box):
			continue
		if mirror:
			start = maxf(start, box.end.x + gap)
		else:
			end = minf(end, box.position.x - gap)
	var cut: Rect2 = Rect2(start, dock.position.y, end - start, dock.size.y)
	return cut if GuideDock.has_room(cut, dp) else dock


## Row 113 (option B): the room for the card over a modal, found from the measured rects of its
## visible buttons, labels and text panels (the scrim that fills the view is no part) and the ad
## band: the largest empty rect of the safe rect, 8 dp from each of them, in which the prompt
## shows without scrolling. Empty where none fits: the card then stays in its dock on the opaque
## plate (`Plate.opaque`). It trial-fits the card (`fit`), so it leaves the card laid for `free`.
static func free_dock(
	modal: Node,
	safe_rect: Rect2,
	view: Vector2,
	dp: float,
	mirror: bool,
	settings: GuideSettingsDef,
	fit: GuideCardFit,
	visible_rect: Callable,
	ad_band: Callable
) -> Rect2:
	var taken: Array[Rect2] = GuideFreeRect.taken(modal, Rect2(Vector2.ZERO, view), visible_rect)
	var band: Rect2 = ad_band.call()
	if band.has_area():
		taken.append(band.grow(8.0 * dp))
	var cap: Vector2 = Vector2(
		settings.card_max_width_dp * dp,
		safe_rect.size.y * settings.height_pct(safe_rect.size.y / dp) / 100.0
	)
	var least: Vector2 = Vector2.ONE * GuideDock.MIN_DP * dp
	var free: Rect2 = GuideFreeRect.find(safe_rect, taken, 8.0 * dp, cap, least, mirror)
	if not free.has_area():
		return free
	fit.skip.visible = false  # Over a modal Skip is hidden.
	fit.fit(free.size.x, free.size.y, dp, mirror, settings, true)
	var shown: float = fit.scroll.custom_minimum_size.y
	var scrolls: bool = shown < fit.content.get_combined_minimum_size().y - 0.5
	return Rect2() if scrolls or fit.card.size.y > free.size.y + 0.5 else free


## Whether the card's visible Next is under 8 dp from a visible button of `modal`.
static func touches_modal(modal: Node, fit: GuideCardFit, dp: float) -> bool:
	return GuideLookup.touches(Rect2(fit.next.global_position, fit.next.size), modal, dp)
