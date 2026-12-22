extends "res://game/meta/progression_service.gd"
## A Progression for the result screen's tests (P532): the XP total and the rank titles are the
## test's. Not a suite.

var total: int = 0
var titles: bool = false  ## True: the shipped titles in place of "Rank1", "Rank2".


func xp() -> int:
	return total


func title(rank_number: int) -> String:
	if titles:
		return (load(DEF_PATH) as ProgressionDef).rank_titles[rank_number - 1]
	return "Rank%d" % rank_number
