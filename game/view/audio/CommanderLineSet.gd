class_name CommanderLineSet
extends Resource
## One faction's commander lines (ADR 0057 Amendment 1): its lists per event and count bucket. The
## instances are `res://data/audio/commander_<faction id>.tres`. An empty set means "no lines yet":
## the commander says nothing and the old chirps still play (plan row CV5b).

@export var lists: Array[CommanderLineList] = []
@export var volume_db: float = 0.0


## The list that answers `event` merged `count` times: of the lists of that event, the one with the
## largest `count_min` at or under `count`. Null when the side has none for it.
func list_for(event: StringName, count: int) -> CommanderLineList:
	var best: CommanderLineList = null
	for list: CommanderLineList in lists:
		if list.event != event or list.count_min > count or list.streams.is_empty():
			continue
		if best == null or list.count_min > best.count_min:
			best = list
	return best


## Whether the side has at least one line.
func is_empty() -> bool:
	for list: CommanderLineList in lists:
		if not list.streams.is_empty():
			return false
	return true
