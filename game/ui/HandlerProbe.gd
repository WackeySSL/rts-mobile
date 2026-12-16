class_name HandlerProbe
extends RefCounted
## A timing shim for one `ticked` handler (row 211, the perf arena only): the arena reconnects the
## handler through `run`, which calls it and adds the microseconds to `usec`. Report-only; it
## allocates nothing per tick.

var label: String = ""
var usec: int = 0  ## The time of every call so far.
var _target: Callable = Callable()
var _from: Signal = Signal()  ## What it was attached to: it leaves when its target is freed.


func _init(target: Callable = Callable(), name_of: String = "") -> void:
	_target = target
	label = name_of


## The signal's handler: calls the real one and keeps its time.
func run(tick: int) -> void:
	if not _target.is_valid():  # A freed handler no longer disconnects itself through us.
		_from.disconnect(run)
		return
	var began: int = Time.get_ticks_usec()
	_target.call(tick)
	usec += Time.get_ticks_usec() - began


## Puts every handler of `signal_from` (a `ticked`) that is not through a probe yet through one, in
## the same order and with the same flags (the card's own handler too: its recording is a cost
## worth seeing); returns the new probes, none for a second call with nothing new. Each is named
## for its node, with the method when it is not `_on_ticked`, and `#n` when a name repeats. Only
## the perf arena attaches: a handler that disconnects itself by its own callable (the tutorial
## director's) is not in it. The caller keeps the probes: a signal does not hold a RefCounted.
static func attach(signal_from: Signal) -> Array[HandlerProbe]:
	var found: Array = []
	for connection: Dictionary in signal_from.get_connections():
		if not (connection["callable"] as Callable).get_object() is HandlerProbe:
			found.append(connection)
	for connection: Dictionary in found:
		signal_from.disconnect(connection["callable"])
	var probes: Array[HandlerProbe] = []
	var names: Dictionary[String, int] = {}
	for connection: Dictionary in found:
		var callable: Callable = connection["callable"]
		var owner: Object = callable.get_object()
		var label_text: String = owner.name if owner is Node else str(owner)
		var method: String = callable.get_method()
		if method != "" and method != "_on_ticked":
			label_text += "." + method
		names[label_text] = names.get(label_text, 0) + 1
		if names[label_text] > 1:
			label_text += "#%d" % names[label_text]
		var probe: HandlerProbe = HandlerProbe.new(callable, label_text)
		probe._from = signal_from
		probes.append(probe)
		signal_from.connect(probe.run, int(connection["flags"]))
	return probes


## True when `handler` hears `signal_from`, connected directly or through a probe (a test of the
## perf arena's wiring cannot ask `is_connected(handler)` once `attach` has run).
static func wraps(signal_from: Signal, handler: Callable) -> bool:
	if signal_from.is_connected(handler):
		return true
	for connection: Dictionary in signal_from.get_connections():
		var probe: HandlerProbe = (connection["callable"] as Callable).get_object() as HandlerProbe
		if probe != null and probe._target == handler:
			return true
	return false


## How many handlers of `signal_from` run without a probe (connected after the last `attach`).
static func unprobed(signal_from: Signal) -> int:
	var n: int = 0
	for connection: Dictionary in signal_from.get_connections():
		n += int(not (connection["callable"] as Callable).get_object() is HandlerProbe)
	return n
