class_name TurretAim
extends RefCounted
## The shots of one tick as the unit layer shows them (P896): a SHOT turns its shooter's turret to
## the shot's own bearing at once, so the barrel and the flash agree on the first shot of a target
## (the turret eases to a target at `turn_rate`, a few frames behind the sim's first shot). The
## bearing is the event's (shooter to target, grid angle), never a sprite's: view only and the same
## on every device. `note` is called with each published tick and keeps the newest bearing of each
## shooter; `bearing` is one lookup per row in the frame that shows them, then `clear`.

var _by_id: Dictionary[int, float] = {}


## Notes the SHOTs of `snap`'s tick.
func note(snap: MatchSnapshot) -> void:
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.SHOT:
			_by_id[events[at + 1]] = atan2(
				float(events[at + 7] - events[at + 3]), float(events[at + 6] - events[at + 2])
			)


## Wakes the calm rigs of `rigs` (the rows of `snap`) that shot: their turret has to turn.
func wake(snap: MatchSnapshot, rigs: Array[Node2D]) -> void:
	for id: int in _by_id:
		var row: int = snap.index_of(id)
		if row >= 0 and row < rigs.size() and rigs[row] != null:
			(rigs[row] as UnitRig).calm_to = -1.0


## The bearing of the newest noted SHOT of unit `id`, NAN for none.
func bearing(id: int) -> float:
	return _by_id.get(id, NAN)


func is_empty() -> bool:
	return _by_id.is_empty()


func clear() -> void:
	_by_id.clear()
