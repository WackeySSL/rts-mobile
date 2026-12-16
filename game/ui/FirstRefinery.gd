class_name FirstRefinery
extends RefCounted
## The "BUILD FIRST" hint of the build drawer (row 239): the faction's refinery is the only income
## and costs most of the starting credits, so its card says to build it before anything else until
## the local player owns one. The refinery is found by its role in the snapshot (a dock tile, as
## `PlayerView.is_refinery` reads it), never by name. While the refinery's own requirement is
## missing (its card is LOCKED), the hint sits on that requirement's card instead (row 239, option
## a). A construction site counts as owned; the badge comes back if the last refinery is lost.

## The words on the card (one place, the copy awaits the owner's yes).
const WORD: String = "BUILD FIRST"


## Whether the card of `type` carries the hint, while `owned` (own rows per type, sites included)
## holds no refinery of the player's `faction` (-1 for any): on the refinery's card once its
## requirement stands (`complete`, finished own rows per type), else on that requirement's card
## (one hop through `type_requires`, the Turbine Hall at the start) until one is placed. Built and
## placed is the player's own step: the card that is LOCKED, queued or filling shows nothing
## (`ItemTile.set_first`).
static func shows(
	snap: MatchSnapshot,
	faction: int,
	owned: PackedInt32Array,
	complete: PackedInt32Array,
	type: int
) -> bool:
	var refinery: int = -1
	for other: int in snap.type_dock_x.size():
		if not _kin(snap, faction, other):
			continue
		if other < owned.size() and owned[other] > 0:
			return false
		if refinery < 0:
			refinery = other
	if refinery < 0:
		return false
	var needs: int = snap.type_requires[refinery]
	if needs < 0 or (needs < complete.size() and complete[needs] > 0):
		return _kin(snap, faction, type)
	return type == needs and (needs >= owned.size() or owned[needs] == 0)


static func _kin(snap: MatchSnapshot, faction: int, type: int) -> bool:
	var of: int = snap.type_faction[type]
	var docks: bool = snap.type_dock_x[type] != 0 or snap.type_dock_y[type] != 0
	return docks and snap.type_tab[type] == World.Tab.STRUCTURES and (of < 0 or of == faction)
