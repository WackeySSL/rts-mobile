class_name GuideFreeRect
extends RefCounted
## Finds the room for the guide card over a modal (row 113, option B): the largest empty rectangle
## of a region that stands a gap clear of every rect taken (the modal's buttons, labels and text
## panels). A pure function of rects, so it is tested on crafted inputs; it knows no node and no
## time. Base px.


## The largest rect inside `region` that stands `gap` or more from every rect of `taken`, at most
## `cap` big, at least `least` each way. It starts at the left of its free run (the right when
## `mirror`) and at the top of its band, so it stays beside the control it serves. An empty rect
## when none is big enough. The scan is over the bands between two distinct band edges, about
## O(n^2) bands at worst, each one linear sweep; it runs when the layout changes, never per frame.
## For one top, a lower bottom only adds blocks, so the run never widens while every block starts
## at or before the region's right end: the scan of that top then stops once no lower bottom can be
## wide enough or win (the same test as the winner's). A block starting past the end widens the run
## when it joins (the sweep's last gap ends at it), so with one the scan goes on as before.
static func find(
	region: Rect2, taken: Array[Rect2], gap: float, cap: Vector2, least: Vector2, mirror: bool
) -> Rect2:
	var cuts: Array[float] = [region.position.y, region.end.y]
	for part: Rect2 in taken:
		cuts.append(clampf(part.position.y - gap, region.position.y, region.end.y))
		cuts.append(clampf(part.end.y + gap, region.position.y, region.end.y))
	cuts.sort()
	var edges: PackedFloat64Array = PackedFloat64Array()
	for cut: float in cuts:
		if edges.is_empty() or cut != edges[edges.size() - 1]:
			edges.append(cut)  # A repeated edge only repeats bands, which never win again.
	var blocks: Blocks = Blocks.new(taken, gap)
	var bounded: bool = blocks.lefts.is_empty() or blocks.lefts[-1] <= region.end.x
	var deepest: float = edges[edges.size() - 1]
	var best: Rect2 = Rect2()
	var best_area: float = 0.0
	for first: int in edges.size():
		var top: float = edges[first]
		var tallest: float = minf(deepest - top, cap.y)
		for last: int in range(first + 1, edges.size()):
			var height: float = edges[last] - top
			if height < least.y - 0.01:
				continue
			var run: Vector2 = blocks.widest_run(region, top, edges[last])
			var width: float = minf(run.y - run.x, cap.x)
			if width < least.x - 0.01 or width * tallest <= best_area + 0.01:
				if bounded:
					break  # No lower bottom is wider, so none fits or wins.
				continue
			var area: float = width * minf(height, cap.y)
			if area <= best_area + 0.01:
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


## The taken rects grown by the gap, sorted by their left edge once, for `widest_run`.
class Blocks:
	var tops: PackedFloat64Array = PackedFloat64Array()  ## Each rect's top less the gap.
	var feet: PackedFloat64Array = PackedFloat64Array()  ## Its foot plus the gap.
	## Its left less the gap and its right plus it, single precision as a `Vector2` holds them.
	var lefts: PackedFloat32Array = PackedFloat32Array()
	var rights: PackedFloat32Array = PackedFloat32Array()

	func _init(taken: Array[Rect2], gap: float) -> void:
		var order: Array[Rect2] = taken.duplicate()
		order.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		for part: Rect2 in order:
			tops.append(part.position.y - gap)
			feet.append(part.end.y + gap)
			lefts.append(part.position.x - gap)
			rights.append(part.end.x + gap)

	## The widest span (start, end) of `region`'s width that no block blocks anywhere between
	## `top` and `bottom`.
	func widest_run(region: Rect2, top: float, bottom: float) -> Vector2:
		var best: Vector2 = Vector2.ZERO
		var from: float = region.position.x
		for at: int in lefts.size():
			if tops[at] < bottom - 0.01 and feet[at] > top + 0.01:
				if lefts[at] - from > best.y - best.x:
					best = Vector2(from, lefts[at])
				from = maxf(from, rights[at])
		if region.end.x - from > best.y - best.x:
			best = Vector2(from, region.end.x)
		return best
