extends GdUnitTestSuite
## The guide sweep's rule for the HUD parts it counts (P619c, `support/hud_parts_seen.gd`): a part
## counts only while the player can see it (visible in the tree, alpha above 0), and a reserved slot
## while its node is not faded. The pause menu's fade takes every part out; a visible part under the
## card still fails the sweep's check.

const Seen: GDScript = preload("res://tests/ui/tutorial/support/hud_parts_seen.gd")

var _layer: CanvasLayer
var _hud: Control


func before_test() -> void:
	_layer = auto_free(CanvasLayer.new())
	_hud = Control.new()
	_hud.name = "Hud"
	_layer.add_child(_hud)
	for node_name: String in ["EconomyPill", "BuildButton", "RevealBadge", "AttackToast"]:
		var part: Control = Control.new()
		part.name = node_name
		_hud.add_child(part)
	add_child(_layer)


func _parts() -> Dictionary[StringName, Rect2]:
	return {
		HudCorners.PILL: Rect2(0, 0, 100, 40),
		HudCorners.BUILD: Rect2(500, 300, 64, 64),
		HudCorners.REVEAL: Rect2(500, 200, 48, 48),
		HudCorners.TOAST: Rect2(200, 0, 140, 48),
	}


func _part(node_name: String) -> Control:
	return _hud.get_node(node_name) as Control


func test_a_visible_part_under_the_card_still_counts_and_fails() -> void:
	var card: Rect2 = Rect2(450, 180, 200, 200)  # Over BUILD and the badge.
	var counted: Dictionary[StringName, Rect2] = Seen.seen(_layer, _parts())
	assert_array(counted.keys()).contains_exactly_in_any_order(
		[HudCorners.PILL, HudCorners.BUILD, HudCorners.REVEAL, HudCorners.TOAST]
	)
	var covered: Array[StringName] = []
	for part: StringName in counted:
		if card.intersection(counted[part]).get_area() > 4.0:
			covered.append(part)
	assert_array(covered).contains_exactly_in_any_order([HudCorners.BUILD, HudCorners.REVEAL])


func test_the_pause_fade_takes_every_part_out() -> void:
	for part: Node in _hud.get_children():
		(part as Control).modulate = Color(1, 1, 1, 0)  # As PauseMenu._hide_hud does.
	assert_dict(Seen.seen(_layer, _parts())).is_empty()


func test_a_fade_on_a_parent_counts_too() -> void:
	_hud.modulate.a = 0.0
	assert_dict(Seen.seen(_layer, _parts())).is_empty()


func test_a_hidden_part_does_not_count_but_an_empty_reserved_slot_does() -> void:
	_part("BuildButton").visible = false
	_part("RevealBadge").visible = false  # No sweep on: its slot stays reserved.
	_part("AttackToast").visible = false  # No attack: its slot stays reserved.
	var counted: Dictionary[StringName, Rect2] = Seen.seen(_layer, _parts())
	assert_array(counted.keys()).contains_exactly_in_any_order(
		[HudCorners.PILL, HudCorners.REVEAL, HudCorners.TOAST]
	)


func test_a_part_with_no_node_counts_as_before() -> void:
	var parts: Dictionary[StringName, Rect2] = {HudCorners.BAR: Rect2(0, 300, 200, 64)}
	assert_dict(Seen.seen(_layer, parts)).contains_keys([HudCorners.BAR])
