extends CommanderVoice
## A CommanderVoice that records every offer it is given and whether the queue took it (CV10, the
## end-to-end suite). Not a test suite; a file of its own because an inner class with a script base
## is not allowed (test_inner_classes_extend_engine_classes).

## Every call of `offer`, as `[id, count]`, in order.
var offered: Array[Array] = []
## The calls the queue took (the Commander bus could play and the event is known).
var accepted: Array[Array] = []


func offer(id: StringName, count: int = 1) -> bool:
	offered.append([id, count])
	var taken: bool = super.offer(id, count)
	if taken:
		accepted.append([id, count])
	return taken


## How many times `id` was offered.
func times(id: StringName) -> int:
	var total: int = 0
	for entry: Array in offered:
		if entry[0] == id:
			total += 1
	return total


## The counts `id` was offered with, in order.
func counts_of(id: StringName) -> Array[int]:
	var found: Array[int] = []
	for entry: Array in offered:
		if entry[0] == id:
			found.append(entry[1])
	return found
