extends GdUnitTestSuite
## Row 211 PR A: the per-node `_process` probe (report-only). Stamp nodes sit around each node with
## a `_process` and keep the engine's order; the stamps only write two numbers; the differences are
## taken after the draw and land in the publish or the other column; the keys exist only with a
## probe; a node attached later is counted unprobed.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")

var _order: Array[String] = []
var _arena: Node2D = null
var _calls: Array[String] = []


class Worker:
	extends Node
	var log: Array[String]
	var spin_usec: int = 0

	func _process(_delta: float) -> void:
		log.append(String(name))
		var from: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - from < spin_usec:
			pass


class Plain:
	extends Node


func after_test() -> void:
	if is_instance_valid(_arena):
		ArenaRig.close(self, _arena)
	_order.clear()


func _tree() -> Node:
	var root: Node = auto_free(Node.new())
	add_child(root)
	for label: String in ["A", "B"]:
		var worker: Worker = Worker.new()
		worker.name = label
		worker.log = _order
		root.add_child(worker)
	var plain: Plain = Plain.new()
	plain.name = "Plain"
	root.add_child(plain)  # No `_process`: no stamps.
	return root


func test_every_process_node_is_stamped_and_the_order_is_kept() -> void:
	var root: Node = _tree()
	var probe: ProcessProbe = ProcessProbe.new()
	assert_int(probe.attach(root)).is_equal(2)
	assert_int(probe.attach(root)).is_equal(0)  # Again: nothing new.
	assert_array(Array(probe.labels)).is_equal(["A", "B"])
	assert_int(probe.unprobed()).is_equal(0)
	var names: Array[String] = []
	for child: Node in root.get_children():
		names.append(String(child.name) if not child is PerfStamp else "stamp")
	assert_array(names).is_equal(["stamp", "A", "stamp", "stamp", "B", "stamp", "Plain"])
	_order.clear()
	await await_idle_frame()
	assert_array(_order).is_equal(["A", "B"])  # The engine's order is the one it had.


func test_values_land_in_the_tick_or_the_other_column() -> void:
	var root: Node = _tree()
	var probe: ProcessProbe = ProcessProbe.new()
	probe.attach(root)
	(root.get_child(1) as Worker).spin_usec = 3000  # A spends 3 ms.
	probe.on = true
	await await_idle_frame()
	probe.collect(true)  # A publish frame.
	(root.get_child(1) as Worker).spin_usec = 0
	probe.on = true
	await await_idle_frame()
	probe.collect(false)
	assert_float(probe.tick_ms[0][0]).is_greater_equal(3.0)
	assert_float(probe.other_ms[0][0]).is_less(3.0)
	assert_int(probe.tick_ms[1].size()).is_equal(1)
	assert_int(probe.other_ms[1].size()).is_equal(1)
	assert_bool(probe.on).is_false()  # Off until the next frame's top.


func test_nothing_is_written_while_off_and_stamping_does_not_aggregate() -> void:
	var root: Node = _tree()
	var probe: ProcessProbe = ProcessProbe.new()
	probe.attach(root)
	await await_idle_frame()  # Off: no stamp.
	assert_int(probe.stamps[0]).is_equal(0)
	probe.on = true
	var size: int = probe.stamps.size()
	await await_idle_frame()
	assert_int(probe.stamps[0]).is_greater(0)  # Raw stamps only ...
	assert_int(probe.tick_ms[0].size() + probe.other_ms[0].size()).is_equal(0)  # ... no columns.
	assert_int(probe.stamps.size()).is_equal(size)  # Preallocated: no growth in a frame.


func test_a_node_attached_later_is_counted_unprobed() -> void:
	var root: Node = _tree()
	var probe: ProcessProbe = ProcessProbe.new()
	probe.attach(root)
	var late: Worker = Worker.new()
	late.name = "Late"
	root.add_child(late)
	assert_int(probe.unprobed()).is_equal(1)
	probe.attach(root)
	assert_int(probe.unprobed()).is_equal(0)


func test_the_keys_exist_only_with_a_probe_and_are_built_after_the_draw() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	assert_bool(hud.summary().has("tick_process_p95_ms")).is_false()
	var root: Node = _tree()
	var probe: ProcessProbe = ProcessProbe.new()
	probe.attach(root)
	hud.set_node_probe(probe)
	hud._x.begin_frame()  # The top of a frame: the stamps are on, nothing is filed.
	assert_bool(probe.on).is_true()
	assert_int(probe.tick_ms[0].size()).is_equal(0)
	hud._x.end_frame(true, true)  # The frame's record, after the draw: filed here.
	assert_int(probe.tick_ms[0].size()).is_equal(1)
	var s: Dictionary = hud.summary()
	assert_array((s["tick_process_p95_ms"] as Dictionary).keys()).is_equal(["A", "B"])
	assert_array((s["other_process_p95_ms"] as Dictionary).keys()).is_equal(["A", "B"])
	assert_int(s["tick_process_unprobed"]).is_equal(0)
	hud._x.reset()
	assert_int(probe.tick_ms[0].size()).is_equal(0)


func test_the_perf_arena_probes_its_layers_and_leaves_nothing_unprobed() -> void:
	_arena = ArenaRig.open(self, _calls)
	var s: Dictionary = _arena.hud.summary()
	var tick: Dictionary = s["tick_process_p95_ms"]
	for layer: String in ["UnitLayer", "BuildingLayer", "EffectsLayer", "FogLayer"]:
		assert_bool(tick.has(layer)).override_failure_message(layer).is_true()
	assert_int(s["tick_process_unprobed"]).is_equal(0)
