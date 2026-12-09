class_name OreStage
extends RefCounted
## The three looks of an ore cell (plan row 104): FULL above two thirds of the most a cell holds,
## HALF above one third, DRY at or below it. The one rule both the field art (`FieldLayer`) and the
## AI's view (`PlayerView.ore_stage`) read, so the AI knows no more of the ore than a player sees.

const FULL: int = 0
const HALF: int = 1
const DRY: int = 2


## The stage of a cell holding `amount` of at most `most` units.
static func of(amount: int, most: int) -> int:
	if amount * 3 > most * 2:
		return FULL
	return HALF if amount * 3 > most else DRY
