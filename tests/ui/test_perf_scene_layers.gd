extends GdUnitTestSuite
## The perf arena scene draws what a real match draws (ROADMAP Phase 4b's performance row): every
## view node of `scenes/main.tscn` (a node whose script lies in `game/view/`) stands in
## `scenes/dev/perf_arena.tscn` under the same name, with the same script and the same saved
## properties, node paths included. What differs on purpose is listed below with its reason; a new
## layer or a new wire in the match scene fails here until the perf scene has it or the list says
## why not. An entry that no longer differs fails too, so the lists cannot go stale. The layers
## stand in the same order, and every wire of the perf scene holds a node once it is instantiated: a
## path missing from its node's `node_paths` reads the same in the file and is null in the scene.

const MATCH_SCENE: String = "res://scenes/main.tscn"
const PERF_SCENE: String = "res://scenes/dev/perf_arena.tscn"
const VIEW_DIR: String = "res://game/view/"
## View nodes the perf scene leaves out, by name.
const MISSING: Dictionary[String, String] = {
	"Main": "the match scene's own root; perf_arena.gd is this scene's",
	"MarkerLayer": "marks an order the player gave; nobody plays here",
	"RallyLayer": "player 1's rally flags: a few at most, and only where an AI plays it",
	"GhostLayer": "the placement ghost; nobody plays here",
	"DeployMarkerLayer": "marks an HQ vehicle's deploy order; no arena starts with one",
	"CarryMarkLayer": "the Board, Unload and Mine aims; nobody plays here",
	"MissionMarkers": "draws a mission's areas; no arena is a mission",
	"MissionObjects": "draws a mission's objects; no arena is a mission",
	"UiSounds": "sounds of the player's taps; nobody plays here",
	"UnitVoices": "answers to the player's orders; nobody plays here",
	"CommanderVoice": "lines for the player; nobody plays here",
}
## `GhostMemoryLayer` stands elsewhere: it is alone at its z, and with `reveal_enemies` draws nothing.
const ELSEWHERE: String = "GhostMemoryLayer"
## Properties that differ, as "Node.property".
const DIFFERENT: Dictionary[String, String] = {
	"LifeFx.reveal_enemies": "every enemy is drawn, so the load does not hang on the fog",
	"UnitLayer.reveal_enemies": "as LifeFx",
	"BuildingLayer.reveal_enemies": "as LifeFx",
	"ProjectileLayer.reveal_enemies": "as LifeFx",
	"EffectsLayer.reveal_enemies": "as LifeFx",
	"AirLayer.reveal_enemies": "as LifeFx",
	"GhostMemoryLayer.reveal_enemies": "as LifeFx",
	"BattleSounds.reveal_enemies": "as LifeFx",
	"WallLayer.relief_only": "flat arenas raise their rock walls too: heavier than a match",
	"StrikeMarkerLayer.aim": "nobody aims here; the warning of a strike in the air needs no aim",
}


func test_every_view_node_of_the_match_scene_is_in_the_perf_scene() -> void:
	var play: Dictionary[String, Dictionary] = _view_nodes(MATCH_SCENE)
	var perf: Dictionary[String, Dictionary] = _view_nodes(PERF_SCENE)
	assert_int(play.size()).is_greater(20)
	var missing: Array[String] = []
	for node: String in play:
		if not perf.has(node):
			missing.append(node)
	missing.sort()
	var allowed: Array[String] = MISSING.keys()
	allowed.sort()
	assert_array(missing).is_equal(allowed)
	for node: String in perf:
		assert_bool(play.has(node)).override_failure_message("%s: perf only" % node).is_true()


func test_the_shared_view_nodes_are_wired_alike() -> void:
	var play: Dictionary[String, Dictionary] = _view_nodes(MATCH_SCENE)
	var perf: Dictionary[String, Dictionary] = _view_nodes(PERF_SCENE)
	var different: Array[String] = []
	for node: String in perf:
		var ours: Dictionary = perf[node]
		var theirs: Dictionary = play.get(node, {})
		var names: Array = ours.keys()
		for property: String in theirs:
			if not names.has(property):
				names.append(property)
		for property: String in names:
			if ours.get(property) != theirs.get(property):
				different.append("%s.%s" % [node, property])
	different.sort()
	var allowed: Array[String] = DIFFERENT.keys()
	allowed.sort()
	assert_array(different).is_equal(allowed)


func test_the_shared_view_nodes_stand_in_the_same_order() -> void:
	var perf: Array[String] = _view_nodes(PERF_SCENE).keys()
	var play: Array[String] = _view_nodes(MATCH_SCENE).keys()
	play = play.filter(func(node: String) -> bool: return perf.has(node))
	play.erase(ELSEWHERE)
	perf.erase(ELSEWHERE)
	assert_array(perf).is_equal(play)


func test_every_wire_of_the_perf_scene_holds_a_node() -> void:
	var packed: PackedScene = load(PERF_SCENE)
	var state: SceneState = packed.get_state()
	var scene: Node = auto_free(packed.instantiate())
	var wires: int = 0
	for index: int in state.get_node_count():
		var node: Node = scene.get_node(state.get_node_path(index))
		for property: int in state.get_node_property_count(index):
			if not state.get_node_property_value(index, property) is NodePath:
				continue
			var wire: StringName = state.get_node_property_name(index, property)
			wires += 1
			(
				assert_bool(node.get(wire) is Node)
				. override_failure_message("%s.%s is null" % [node.name, wire])
				. is_true()
			)
	assert_int(wires).is_greater(40)


## The saved properties of each view node of the scene at `path`, by node name; a resource stands as
## its path and a value as its text, so two scenes compare by what they say.
func _view_nodes(path: String) -> Dictionary[String, Dictionary]:
	var state: SceneState = (load(path) as PackedScene).get_state()
	var out: Dictionary[String, Dictionary] = {}
	for node: int in state.get_node_count():
		var properties: Dictionary = {}
		for index: int in state.get_node_property_count(node):
			var value: Variant = state.get_node_property_value(node, index)
			var text: String = value.resource_path if value is Resource else var_to_str(value)
			properties[String(state.get_node_property_name(node, index))] = text
		if String(properties.get("script", "")).begins_with(VIEW_DIR):
			out[String(state.get_node_name(node))] = properties
	return out
