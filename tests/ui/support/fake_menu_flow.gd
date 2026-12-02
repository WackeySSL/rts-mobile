extends "res://game/ui/menu/menu_flow_service.gd"
## A MenuFlow for the result screen's tests (P532). Not a suite. It owns the runner it is given,
## hands out the award it is given and counts `restart` and `leave_match`, each of which waits for
## `release` so a test can tap a second time while the first still runs.

signal release

var runner: MatchRunner
var award: XpAward
var restarts: int = 0
var setup: MatchSetup
var last_screen: StringName = &"unset"
var leaves: int = 0
## Not OK: `restart` returns it at once and `leave_match` returns at once (a refused, busy call).
var refuse: Error = OK
## A mission's result (P712): the summary and the next mission it hands out, and the missions
## `start_mission` was asked to start (it waits for `release` too).
var summary: MatchSummary
var next: MissionDef
var started: Array[StringName] = []
## The mission `current_mission` names (P733's retry), or null.
var mission: MissionDef
## `start_mission`'s `after_rewarded`, per call.
var rewarded_starts: Array[bool] = []


func current_runner() -> MatchRunner:
	return runner


func current_setup() -> MatchSetup:
	return setup


func last_award() -> XpAward:
	return award


func restart() -> Error:
	restarts += 1
	if refuse != OK:
		return refuse
	await release
	return OK


func leave_match(screen: StringName = &"") -> void:
	leaves += 1
	last_screen = screen
	if refuse != OK:
		return
	await release


func last_summary() -> MatchSummary:
	return summary


func current_mission() -> MissionDef:
	return mission


func next_mission() -> MissionDef:
	return next


func start_mission(def: MissionDef, after_rewarded: bool = false) -> Error:
	started.append(def.id)
	rewarded_starts.append(after_rewarded)
	if refuse != OK:
		return refuse
	await release
	return OK
