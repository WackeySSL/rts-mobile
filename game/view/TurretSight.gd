class_name TurretSight
extends RefCounted
## Whether a SHOT record kicks a unit's turret (split out of `UnitLayer`, P211, no change in what it
## does): the shooter is a unit whose art has a turret (a squad has none), and the local player owns
## it or sees its tile in this tick's fog. The table of types with a turret is made once a match.

var _serial: int = -1  ## match_serial `_has_turret` was built for.
var _has_turret: PackedByteArray = PackedByteArray()  ## Per type index: 1 for a turret on its art.


## `[SHOT, shooter id, shooter x, shooter y, ...]` at `at` of `snap`'s events: whether it kicks.
func seen(
	snap: MatchSnapshot, at: int, runner: MatchRunner, world_sort: WorldSort, reveal_enemies: bool
) -> bool:
	var events: PackedInt32Array = snap.events
	var row: int = snap.index_of(events[at + 1])
	if row < 0:
		return false
	if _serial != snap.match_serial:
		_build(snap, world_sort)
	var type: int = snap.type_index[row]
	if type >= _has_turret.size() or _has_turret[type] == 0:
		return false
	var player: int = FogLayer.local_player_of(runner)
	return (
		reveal_enemies
		or snap.owner[row] == player
		or FogLayer.is_seen(snap, player, events[at + 2], events[at + 3])
	)


## Which types of `snap` have a turret on their sheet, once for each match.
func _build(snap: MatchSnapshot, world_sort: WorldSort) -> void:
	_serial = snap.match_serial
	world_sort.sync()  # The sheets are those of the baked atlas.
	_has_turret.resize(snap.type_ids.size())
	for type: int in _has_turret.size():
		var sheet: IsoSheetDef = world_sort.sheet(snap.type_ids[type])
		_has_turret[type] = (
			1 if sheet != null and sheet.has_part(UnitLayer.PART_NAMES[UnitLayer.TURRET]) else 0
		)
