class_name GuideFreeRect
extends RefCounted
## Finds the room for the guide card over a modal (row 113, option B): the largest empty rectangle
## of a region that stands a gap clear of every rect taken (the modal's buttons, labels and text
## panels). A pure function of rects, so it is tested on crafted inputs; it knows no node and no
## time. Base px.


## The largest rect inside `region` that stands `gap` or more from every rect of `taken`, at most
## `cap` big, at least `least` each way. It starts at the left of its free run (the right when
## `mirror`) and at the top of its band, so it stays beside the control it serves. An empty rect
## when none is big enough. The scan is over the band edges (one pair of cuts each), run when the
## layout changes and never per frame.
static func find(
	region: Rect2, taken: Array[Rect2], gap: float, cap: Vector2, least: Vector2, mirror: bool
) -> Rect2:
	var cuts: Array[float] = [region.position.y, region.end.y]
	for part: Rect2 in taken:
		cuts.append(clampf(part.position.y - gap, region.position.y, region.end.y))
		cuts.append(clampf(part.end.y + gap, region.position.y, region.end.y))
	cuts.sort()
	var best: Rect2 = Rect2()
	var best_area: float = 0.0
	for first: int in cuts.size():
		for last: int in range(first + 1, cuts.size()):
			var top: float = cuts[first]
			var height: float = cuts[last] - top
			if height < least.y - 0.01:
				continue
			var run: Vector2 = _widest_run(region, taken, gap, top, cuts[last])
			var width: float = minf(run.y - run.x, cap.x)
			var area: float = width * minf(height, cap.y)
			if width < least.x - 0.01 or area <= best_area + 0.01:
				continue
			best_area = area
			var left: float = run.y - width if mirror else run.x
			best = Rect2(left, top, width, minf(height, cap.y))
	return best


## The rects of `modal`'s visible text (a label, a `TickerLabel`), buttons and panels, as the player
## sees them (`visible_of` cuts a control by its scroll areas and the screen). The scrim that fills
## `view` is no part. The one node-side call of this class; run when the layout changes.
static func taken(modal: Node, view: Rect2, visible_of: Callable) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: Node in modal.find_children("*", "Control", true, false):
		var part: Control = node as Control
		var text: bool = part is TickerLabel or (part is Label and (part as Label).text != "")
		var shape: bool = part is BaseButton or part is PanelContainer or part is Panel
		if (text or shape) and part.is_visible_in_tree():
			var box: Rect2 = visible_of.call(part)
			if box.has_area() and not box.encloses(view):
				out.append(box)
	return out


## The widest span (start, end) of `region`'s width that no rect of `taken`, grown by `gap`, blocks
## anywhere between `top` and `bottom`.
static func _widest_run(
	region: Rect2, taken: Array[Rect2], gap: float, top: float, bottom: float
) -> Vector2:
	var blocks: Array[Vector2] = []
	for part: Rect2 in taken:
		if part.position.y - gap < bottom - 0.01 and part.end.y + gap > top + 0.01:
			blocks.append(Vector2(part.position.x - gap, part.end.x + gap))
	blocks.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var best: Vector2 = Vector2.ZERO
	var from: float = region.position.x
	for block: Vector2 in blocks:
		if block.x - from > best.y - best.x:
			best = Vector2(from, block.x)
		from = maxf(from, block.y)
	if region.end.x - from > best.y - best.x:
		best = Vector2(from, region.end.x)
	return best
