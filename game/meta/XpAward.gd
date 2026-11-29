class_name XpAward
extends RefCounted
## One award of `Progression.award_match`: a stable id (a counter in the save), the XP it added
## and whether the Double XP bonus was applied. A tutorial lesson's award has the empty id, so
## `apply_bonus` refuses it (lessons never count for ads).

var id: StringName = &""
var base_xp: int = 0
var bonus_applied: bool = false
## The trophies this award earned, in catalog order (ADR 0054 section 6). Empty for none.
var trophies: Array[StringName] = []
## A mission win (ADR 0056 section 13): the stars of this try (1-3) and how many of them are above
## the mission's best before it (the result screen's NEW). 0 for a skirmish or a lesson.
var stars: int = 0
var new_stars: int = 0
