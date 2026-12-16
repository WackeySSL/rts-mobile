class_name FirstRefinery
extends RefCounted
## The "BUILD FIRST" hint of the build drawer (row 239): the faction's refinery is the only income
## and costs most of the starting credits, so its card says to build it before anything else until
## the local player owns one. The refinery is found by its role in the snapshot (a dock tile, as
## `PlayerView.is_refinery` reads it), never by name. A construction site counts as owned; the
## badge comes back if the last refinery is lost.

## The words on the card (one place, the copy awaits the owner's yes).
const WORD: String = "BUILD FIRST"


## Whether the card of `type` carries the hint: `type` is a refinery of the player's `faction`
## (-1 for any) and `owned` (own rows per type, sites included) holds no refinery of it.
static func shows(snap: MatchSnapshot, faction: int, owned: PackedInt32Array, type: int) -> bool:
	if not _kin(snap, faction, type):
		return false
	for other: int in snap.type_dock_x.size():
		if _kin(snap, faction, other) and other < owned.size() and owned[other] > 0:
			return false
	return true


static func _kin(snap: MatchSnapshot, faction: int, type: int) -> bool:
	var of: int = snap.type_faction[type]
	var docks: bool = snap.type_dock_x[type] != 0 or snap.type_dock_y[type] != 0
	return docks and snap.type_tab[type] == World.Tab.STRUCTURES and (of < 0 or of == faction)
