class_name BaseHud
extends RefCounted
## Whether the HUD shows the base parts, the credits, the power and BUILD (B37, Michael
## 2026-12-03): a mission that gives the player no base (a commando mission: units only) hides them,
## since there is nothing to build or to pay for. No data says it; the start state does: the player
## owns no building (a site counts) and no unit that deploys into one. Once the player owns either
## (a deploy, a capture, a trigger's spawn) they show, and stay for the rest of the match. A
## skirmish, the tutorial and every match that is no mission always show them. View only: it reads
## the published snapshot and keeps nothing of the match.


## Whether `player` owns a base in `snap`: a building or a site (a footprint) or a unit that deploys
## into one. Allocates nothing.
static func has_base(snap: MatchSnapshot, player: int) -> bool:
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var foot: PackedInt32Array = snap.type_foot_w
	var deploys: PackedInt32Array = snap.type_deploys_to
	for row: int in owners.size():
		if owners[row] != player:
			continue
		var type: int = types[row]
		if type < foot.size() and foot[type] > 0:
			return true
		if type < deploys.size() and deploys[type] >= 0:
			return true
	return false
