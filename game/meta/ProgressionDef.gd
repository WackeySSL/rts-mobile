class_name ProgressionDef
extends Resource
## Every number of the commander rank and XP (ADR 0045 sections 2-4). The instance is
## `res://data/meta/progression.tres`, where all tuning happens; the defaults here are the ones
## that file holds. Meta only: never loaded by `game/sim`, never in a hash. Integers only.
## Tuning goal: a player who wins about half on Normal reaches rank 4 in about five matches.

## XP of a finished match by outcome (`MatchSummary.OUTCOME_*`); a surrender pays the loss row.
@export var outcome_xp: Dictionary[StringName, int] = {&"win": 100, &"loss": 40, &"draw": 60}
## Percent of `outcome_xp` by opponent level id (the AI difficulty ids).
@export var level_percent: Dictionary[StringName, int] = {&"easy": 70, &"normal": 100, &"hard": 140}
## The level a player with no finished skirmish yet gets preselected on the map select.
@export var first_level: StringName = &"easy"
## Per full minute played, added on top, up to `minute_cap`.
@export var xp_per_minute: int = 4
@export var minute_cap: int = 40
## One-time XP of each tutorial lesson.
@export var lesson_xp: int = 40
## A mission's first win pays `mission_xp` once, and each star the first time it is earned pays
## `star_xp` once (ADR 0056 section 13). Losses and replays pay nothing.
@export var mission_xp: int = 120
@export var star_xp: int = 30
## How many of the latest awards stay open to `apply_bonus`.
@export var awards_kept: int = 8
## The smallest multiplier `apply_bonus` accepts (1 would grant nothing).
@export var min_bonus_multiplier: int = 2
## XP needed for rank 1, 2, 3, ...: starts at 0 and rises (a data test checks it).
@export var rank_xp: PackedInt32Array = PackedInt32Array([0, 100, 250, 500, 900, 1400, 2000])
## One original title per rank, same length as `rank_xp`.
@export var rank_titles: PackedStringArray = PackedStringArray(
	["Recruit", "Scout", "Lancer", "Warden", "Marshal", "Strategist", "Commander"]
)
## Locks: {rank, kind (&"map" or &"level"), id}. A kind and id with no row is open from the start.
@export var unlocks: Array[Dictionary] = [
	{&"rank": 2, &"kind": &"map", &"id": &"map_2"},
	{&"rank": 3, &"kind": &"level", &"id": &"hard"},
	{&"rank": 4, &"kind": &"map", &"id": &"map_3"},
]


## What rank `rank` opens: its row of `unlocks`, or {} when it opens nothing.
func unlock_at(rank: int) -> Dictionary:
	for row: Dictionary in unlocks:
		if int(row[&"rank"]) == rank:
			return row
	return {}


## The highest unlock an award opened on its way from rank `from` to rank `to`, or {}.
func highest_unlock(from: int, to: int) -> Dictionary:
	for rank: int in range(to, from, -1):
		var row: Dictionary = unlock_at(rank)
		if not row.is_empty():
			return row
	return {}
