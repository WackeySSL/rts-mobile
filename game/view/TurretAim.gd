class_name TurretAim
extends RefCounted
## The shots of one tick as the unit layer shows them (P896): a SHOT turns its shooter's turret to
## the shot's own bearing at once, so the barrel and the flash agree on the first shot of a target
## (the turret eases to a target at `turn_rate`, a few frames behind the sim's first shot). The
## bearing is the event's (shooter to target, grid angle), never a sprite's: view only and the same
## on every device. `note` is called with each published tick, `bearing` once for each row in the
## frame that shows them, then `clear`. Allocates only while its two arrays grow.

var _ids: PackedInt32Array = PackedInt32Array()
var _angles: PackedFloat64Array = PackedFloat64Array()


## Notes the SHOTs of `snap`'s tick.
func note(snap: MatchSnapshot) -> void:
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.SHOT:
			_ids.append(events[at + 1])
			_angles.append(
				atan2(
					float(events[at + 7] - events[at + 3]), float(events[at + 6] - events[at + 2])
				)
			)


## The bearing of the newest noted SHOT of unit `id`, NAN for none.
func bearing(id: int) -> float:
	for at: int in range(_ids.size() - 1, -1, -1):
		if _ids[at] == id:
			return _angles[at]
	return NAN


func clear() -> void:
	_ids.clear()
	_angles.clear()
