class_name GuideCardClear
extends RefCounted
## Keeps the guide card off the placement buttons (the check mark and the X of `GhostControls`, plan
## row TUT1): a pure function of the card's size, its dock and the buttons' rects, so it is tested
## on crafted inputs at both orientations. Knows no node and no time. Base px.

const GAP_DP: float = 16.0  ## The HUD's spacing: the card stands this far from a placement button.
## Skip sits at least a touch target plus the gap from a placement button, so a tap on the check
## mark can never land on it.
const SKIP_CLEAR_DP: float = GuideRing.MIN_TARGET_DP + GAP_DP


## Where the card of `size` stands in `dock` clear of every rect of `avoid` by `GAP_DP`: its own
## corner first (top, on the scope's side), then the foot of the dock, then the other side of the
## dock at its top and its foot. An empty rect when none is clear: the card folds to its tab.
## `mirror` puts the dock's own side on the left.
static func place(
	size: Vector2, dock: Rect2, avoid: Array[Rect2], dp: float, mirror: bool
) -> Rect2:
	var home: Rect2 = Rect2(dock.position, size)
	if avoid.is_empty():
		return home
	var gap: float = GAP_DP * dp
	var low: float = dock.end.y - size.y
	var far: float = dock.end.x - size.x
	var xs: Array[float] = [dock.position.x, far]
	if mirror:
		xs.reverse()
	for x: float in xs:
		for y: float in [dock.position.y, low]:
			var box: Rect2 = Rect2(Vector2(x, y), size)
			if _clear(box, avoid, gap):
				return box
	return Rect2()


## Whether `box` stands `gap` or more from every rect of `avoid`.
static func _clear(box: Rect2, avoid: Array[Rect2], gap: float) -> bool:
	var near: Rect2 = box.grow(gap - 0.01)
	for part: Rect2 in avoid:
		if near.intersects(part):
			return false
	return true


## Whether a Skip button at `skip` is nearer than `SKIP_CLEAR_DP` to a rect of `avoid`.
static func skip_too_near(skip: Rect2, avoid: Array[Rect2], dp: float) -> bool:
	return not _clear(skip, avoid, SKIP_CLEAR_DP * dp)
