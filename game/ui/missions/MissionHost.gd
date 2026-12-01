class_name MissionHost
extends RefCounted
## Adds the objective card to a mission's match (ADR 0056 section 14, plan row P710a), as
## TutorialHost adds the coach to a lesson's: under the HUD layer, wired to the runner, the HUD's
## state, the strike aim, the side's commander and the match's CoverClock (B22) as the card's clock.
## Nothing for a skirmish or a lesson.


## Adds the card under `main` when its match is a mission; returns it, or null.
static func attach(main: Node, flow_node: Node = null) -> MissionCard:
	var service: Node = flow_node if flow_node != null else MenuFlow
	var setup: MatchSetup = service.call(&"current_setup") as MatchSetup
	var runner: MatchRunner = main.get_node_or_null("MatchRunner") as MatchRunner
	if setup == null or setup.mission_id == &"" or setup.lesson_id != &"" or runner == null:
		return null  # A lesson has CoachMark: the two never stand together.
	if service.call(&"current_runner") != runner:
		return null  # Not the match the flow built (a dev route).
	var mission: MissionDef = MissionCatalog.load_default().find(setup.mission_id)
	var feed: HudStateFeed = _find(main, "HudStateFeed") as HudStateFeed
	var layer: Node = feed.get_parent() if feed != null else main
	var card: MissionCard = MissionCard.new()
	card.runner = runner
	card.reduced = MenuPrefs.reduced_effects()
	card.dock.hud = feed.state if feed != null else null
	card.dock.strike_aim = _find(main, "StrikeAim") as StrikeAim
	card.dock.hud_root = layer
	card.dock.settings = card.settings
	card.controller = _find(main, "PlayerController") as PlayerController
	var cover: CoverClock = _find(main, "CoverClock") as CoverClock
	if cover != null:  # B22: the fold count runs on match time, never behind the map or pause.
		card.clock = cover.now_ms
	if mission != null:
		card.commander_key = StringName("mission.commander.%s.name" % mission.side)
	layer.add_child(card)
	if feed != null:  # Under every HUD control and modal (pause, result, ✓/✗): they take taps first.
		layer.move_child(card, feed.get_index() + 1)
	return card


static func _find(root: Node, type_name: String) -> Node:
	var found: Array[Node] = root.find_children("*", type_name, true, false)
	return found[0] if not found.is_empty() else null
