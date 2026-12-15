class_name HandlerProbe
extends RefCounted
## A timing shim for one `ticked` handler (row 211, the perf arena only): the arena reconnects the
## handler through `run`, which calls it and adds the microseconds to `usec`. Report-only; it
## allocates nothing per tick.

var label: String = ""
var usec: int = 0  ## The time of every call so far.
var _target: Callable = Callable()


func _init(target: Callable = Callable(), name_of: String = "") -> void:
	_target = target
	label = name_of


## The signal's handler: calls the real one and keeps its time.
func run(tick: int) -> void:
	var began: int = Time.get_ticks_usec()
	_target.call(tick)
	usec += Time.get_ticks_usec() - began


## Puts every handler of `signal_from` (a `ticked`) through a probe, in the same order and with the
## same flags (the card's own handler too: its recording is a cost worth seeing); returns the
## probes. Each is named for its node, with the method when it is not `_on_ticked`, and `#n` when a
## name repeats.
static func attach(signal_from: Signal) -> Array[HandlerProbe]:
	var found: Array = signal_from.get_connections()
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
		probes.append(probe)
		signal_from.connect(probe.run, int(connection["flags"]))
	return probes
