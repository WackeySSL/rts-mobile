class_name ProcessProbe
extends RefCounted
## Per-node `_process` time (row 211, report-only, the perf arena only): which view and HUD nodes
## spend the main thread's work on a publish frame and on a frame without one. Each node with a
## `_process` of its own gets a `PerfStamp` right before it and one right after it in the tree, both
## with the node's `process_priority`, so the engine's order (priority, then tree order) is the one
## it had, and no layer's code changes. The stamps only write two numbers into `stamps`; the
## differences are taken and filed after the draw (`collect`, called from the card's frame record),
## outside the measured work window. A node's time includes the `_process` of its descendants of
## the same priority, which run between its two stamps. A node attached later is `unprobed`. A node
## is stamped when its script defines `_process`, even while processing is off (VoicePool and
## DeployMarkerLayer switch it on during play); a stamp pair around an idle node files about 0.
## Left out: the card (and its subtree), the stamps, and the `MatchRunner`, whose own time and
## handlers have their own columns. A node that leaves the tree frees its stamps and drops from
## the report.

var on: bool = false  ## Stamps write only while a run's frame is on (set by the card each frame).
var stamps: PackedInt64Array = PackedInt64Array()  ## Two per node: begin, end (us); -1: not yet.
var labels: PackedStringArray = PackedStringArray()
var tick_ms: Array[PackedFloat64Array] = []  ## Per node, the frames that published a tick.
var other_ms: Array[PackedFloat64Array] = []  ## Per node, the frames that did not.
var marks: PhaseMarks = null  ## The layers' sub-phase stamps, set by the arena.
var _root: Node = null
var _dead: PackedByteArray = PackedByteArray()  ## 1 for a node that left the tree.
var _stamp_nodes: Array[Array] = []  ## Per node, its two stamps.
var _known: Dictionary[int, bool] = {}  ## Instance ids of the nodes stamped.


## Stamps every node under `root` that runs a `_process` of its own and is not stamped yet; returns
## how many were new. Not the card, the stamps or the runner's own hand-off.
func attach(root: Node) -> int:
	_root = root
	var added: int = 0
	for node: Node in _candidates(root):
		if _known.has(node.get_instance_id()):
			continue
		_known[node.get_instance_id()] = true
		var slot: int = labels.size()
		var label: String = String(node.name)
		if labels.has(label):
			label += "#%d" % (slot + 1)
		labels.append(label)
		stamps.resize(labels.size() * 2)
		stamps[slot * 2] = -1
		stamps[slot * 2 + 1] = -1
		_dead.append(0)
		tick_ms.append(PackedFloat64Array())
		other_ms.append(PackedFloat64Array())
		var parent: Node = node.get_parent()
		var begin: PerfStamp = _stamp(node, slot * 2)
		var end: PerfStamp = _stamp(node, slot * 2 + 1)
		parent.add_child(begin)
		parent.move_child(begin, node.get_index())
		node.add_sibling(end)
		_stamp_nodes.append([begin, end])
		node.tree_exiting.connect(_gone.bind(slot), CONNECT_ONE_SHOT)
		added += 1
	return added


## The top of a frame: the stamps are cleared (so a pair from an earlier frame is never filed) and
## switched on.
func begin_frame() -> void:
	stamps.fill(-1)
	on = true
	if marks != null:
		marks.begin_frame()


## Stops the stamps (a frame that is not recorded, or the end of the run).
func stop() -> void:
	on = false
	if marks != null:
		marks.stop()


## A frame was recorded: files each node's time (its end stamp less its begin stamp, 0 when the
## node did not run in this frame) under the frame's kind and stops the stamps.
func collect(published: bool) -> void:
	on = false
	if marks != null:
		marks.collect(published)
	for slot: int in labels.size():
		if _dead[slot] != 0:
			continue
		var begin: int = stamps[slot * 2]
		var spent: int = stamps[slot * 2 + 1] - begin
		var ms: float = spent / 1000.0 if begin >= 0 and spent > 0 else 0.0
		(tick_ms if published else other_ms)[slot].append(ms)


## A new run: the columns cleared, the stamps kept.
func reset() -> void:
	on = false
	if marks != null:
		marks.reset()
	for slot: int in labels.size():
		tick_ms[slot].clear()
		other_ms[slot].clear()
	stamps.fill(-1)


## Whether the slot still has its node (a freed one is left out of the report).
func alive(slot: int) -> bool:
	return _dead[slot] == 0


## How many nodes under the root run a `_process` of their own and have no stamps.
func unprobed() -> int:
	if _root == null or not is_instance_valid(_root):
		return 0
	var count: int = 0
	for node: Node in _candidates(_root):
		count += int(not _known.has(node.get_instance_id()))
	return count


## Whether `node` has a `_process` of its own (running or not) and is not left out.
static func runs_process(node: Node) -> bool:
	if node is PerfStamp or node is PerfHud or node is MatchRunner:
		return false
	var script: Script = node.get_script() as Script
	while script != null:
		for method: Dictionary in script.get_script_method_list():
			if method["name"] == "_process":
				return true
		script = script.get_base_script()
	return false


func _candidates(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if not (node is PerfHud or node is PerfStamp):  # Nor their subtrees.
			var children: Array[Node] = node.get_children()
			children.reverse()  # So the nodes come out in tree order.
			stack.append_array(children)
		if node != root and runs_process(node):
			found.append(node)
	return found


func _stamp(node: Node, index: int) -> PerfStamp:
	var stamp: PerfStamp = PerfStamp.new()
	stamp.name = &"PerfStamp%d" % index
	stamp.sink = self
	stamp.index = index
	stamp.process_priority = node.process_priority
	stamp.process_mode = node.process_mode
	return stamp


## A probed node leaves the tree: its stamps go too, and its slot is left out of the report.
func _gone(slot: int) -> void:
	_dead[slot] = 1
	for stamp: PerfStamp in _stamp_nodes[slot]:
		if is_instance_valid(stamp):
			stamp.queue_free()
