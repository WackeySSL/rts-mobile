extends "res://tests/ui/support/attack_suite.gd"
## What the player sees after a DEPLOY order, in the main scene (plan P862, ADR 0063 section 8,
## `touch-ui-rules`): a refusal of the local player's DEPLOY raises the toast "Can't deploy here"
## (the attack toast's slot and look, no hint line) at the six sizes of `ScreenSizes.ALL`, for
## `deploy_refused_ms`; another player's refusal shows nothing; a tap ends it and an attack cue
## shows over it. A DEPLOYED of a vehicle that is selected alone hands the selection to the new
## Headquarters as a producer tap does (the drawer's tab follows, the drawer stays shut); an
## unselected vehicle, an enemy's and a vehicle selected with other units leave it as it is. The
## vehicle is the shipped `fossil_hq_vehicle`; the Headquarters stands in for the new one.

const REFUSED: Array = [Placement.Reason.OCCUPIED, Placement.Reason.GROUND, Deploy.NOT_THERE]

var _vehicle: int = 0


func before_test() -> void:
	super()
	_more = MORE + [["fossil_hq_vehicle", 14, 12]]


## Opens the scene at `size` and finds the own vehicle.
func _begin(size: Vector2i) -> void:
	await _open(size)
	var snap: MatchSnapshot = _runner.snapshot
	for row: int in snap.unit_count():
		if snap.type_ids[snap.type_index[row]] == &"fossil_hq_vehicle" and snap.owner[row] == 1:
			_vehicle = snap.unit_id[row]
	assert_int(_vehicle).is_greater(0)


## DEPLOY_REFUSED of `vehicle` for `owner`: [11, id, reason, col, line, owner, 0, 0].
func _refuse(owner: int, reason: int = Placement.Reason.OCCUPIED) -> void:
	_tick([World.Event.DEPLOY_REFUSED, _vehicle, reason, 14, 12, owner, 0, 0])


func test_a_refusal_raises_the_toast_at_every_size() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _begin(size)
		_refuse(1)
		await _settle()
		assert_bool(_toast.notice_active()).override_failure_message(str(size)).is_true()
		_expect_toast_placed(str(size))
		assert_str(_title().text).is_equal("Can't deploy here")
		assert_bool(_hint().visible).is_false()
		assert_bool(_cues.active).is_false()
		assert_int(_deploy_layer().refused().size()).is_equal(1)


func test_an_enemys_refusal_shows_nothing() -> void:
	await _begin(ScreenSizes.LANDSCAPE[0])
	_refuse(2)
	await _settle()
	assert_bool(_toast.visible).is_false()
	assert_int(_deploy_layer().refused().size()).is_equal(0)


func test_every_reason_says_the_same_words() -> void:
	await _begin(ScreenSizes.LANDSCAPE[0])
	for reason: int in REFUSED:
		_refuse(1, reason)
		assert_str(_title().text).is_equal("Can't deploy here")
		assert_bool(_toast.notice_active()).is_true()


func test_the_toast_goes_after_deploy_refused_ms() -> void:
	await _begin(ScreenSizes.LANDSCAPE[0])
	var ms: int = _feed.state.settings.deploy_refused_ms
	assert_int(ms).is_equal(2000)
	_refuse(1)
	# The notice runs on the match's covered clock (B22): match time is moved tick by tick.
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	var tick_ms: float = 1000.0 / 15.0
	clock.step()
	_toast._process(0.0)
	for _step: int in int(float(ms) / tick_ms):  # 1933 ms of 2000.
		_runner.snapshot.tick += 1
		clock.step()
		_toast._process(0.0)
	assert_bool(_toast.visible).is_true()
	for _step: int in 2:
		_runner.snapshot.tick += 1
		clock.step()
		_toast._process(0.0)
	assert_bool(_toast.visible).is_false()
	assert_bool(_toast.notice_active()).is_false()


func test_a_tap_ends_the_notice_and_an_attack_cue_shows_over_it() -> void:
	await _begin(ScreenSizes.LANDSCAPE[0])
	_refuse(1)
	await _settle()
	var at: Vector2 = _toast.get_global_rect().get_center()
	TouchEvents.press(get_viewport(), 0, at)
	TouchEvents.release(get_viewport(), 0, at)
	await _settle()
	assert_bool(_toast.visible).is_false()
	assert_int(_sent.size()).is_equal(0)
	_refuse(1)
	_hit(_unit, _edge())
	await _settle()
	assert_bool(_toast.visible).is_true()
	assert_bool(_hint().visible).is_true()
	assert_str(_title().text).is_not_equal(AttackToast.REFUSED_TEXT)
	_cues.dismiss()
	assert_str(_title().text).is_equal(AttackToast.REFUSED_TEXT)  # The notice is still up.
	assert_bool(_hint().visible).is_false()


func test_a_selected_vehicle_hands_its_selection_to_the_new_hq_and_the_tab_follows() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _begin(size)
		var sidebar: BuildSidebar = _hud("BuildSidebar") as BuildSidebar
		sidebar.select_tab(World.Tab.VEHICLES)
		_controller.selection.set_ids(PackedInt32Array([_vehicle]))
		_feed.state.close(HudState.Unfold.DRAWER)
		_deployed(_vehicle, 1)
		await _settle()
		var why: String = str(size)
		assert_array(Array(_controller.selection.selected)).override_failure_message(why).is_equal(
			[_building]
		)
		assert_int(sidebar.tab).override_failure_message(why).is_equal(World.Tab.STRUCTURES)
		assert_bool(_feed.state.is_open(HudState.Unfold.DRAWER)).is_false()


## Lens-2 of #949: with the drawer open the handover still selects the HQ, but the tab stays, so
## a card under the thumb does not change.
func test_with_the_drawer_open_the_handover_keeps_the_tab() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _begin(size)
		var sidebar: BuildSidebar = _hud("BuildSidebar") as BuildSidebar
		sidebar.select_tab(World.Tab.VEHICLES)
		_controller.selection.set_ids(PackedInt32Array([_vehicle]))
		_feed.state.open(HudState.Unfold.DRAWER)
		_deployed(_vehicle, 1)
		await _settle()
		var why: String = str(size)
		assert_array(Array(_controller.selection.selected)).override_failure_message(why).is_equal(
			[_building]
		)
		assert_int(sidebar.tab).override_failure_message(why).is_equal(World.Tab.VEHICLES)
		assert_bool(_feed.state.is_open(HudState.Unfold.DRAWER)).is_true()
		assert_bool(_controller.handing_over).is_false()
		# A producer tap with the drawer open still sets the tab (the handover alone holds it).
		_controller.selection.set_ids(PackedInt32Array([_vehicle]))
		_controller.selection.set_ids(PackedInt32Array([_building]))
		assert_int(sidebar.tab).override_failure_message(why).is_equal(World.Tab.STRUCTURES)


func test_an_unselected_enemy_or_crowded_vehicle_leaves_the_selection_alone() -> void:
	await _begin(ScreenSizes.LANDSCAPE[0])
	_controller.selection.set_ids(PackedInt32Array([_unit]))
	_deployed(_vehicle, 1)  # The vehicle is not selected.
	assert_array(Array(_controller.selection.selected)).is_equal([_unit])
	_controller.selection.set_ids(PackedInt32Array([_vehicle]))
	_deployed(_vehicle, 2)  # Another player's record.
	assert_array(Array(_controller.selection.selected)).is_equal([_vehicle])
	var both: PackedInt32Array = PackedInt32Array([_vehicle, _unit])
	_controller.selection.set_ids(both)
	_deployed(_vehicle, 1)
	assert_array(Array(_controller.selection.selected)).contains_exactly_in_any_order(Array(both))
	assert_bool(_controller.selection.is_selected(_building)).is_false()  # Not the new HQ.


## DEPLOYED of `vehicle` into the own HQ `_building`: [10, vehicle, hq, x, y, owner, 0, 0].
func _deployed(vehicle: int, owner: int) -> void:
	_tick([World.Event.DEPLOYED, vehicle, _building, 7000, 7000, owner, 0, 0])


func _title() -> Label:
	return _labels()[0]


func _hint() -> Label:
	return _labels()[1]


func _labels() -> Array[Label]:
	var found: Array[Label] = []
	for node: Node in _toast.find_children("*", "Label", true, false):
		found.append(node as Label)
	return found


func _deploy_layer() -> DeployMarkerLayer:
	return _main.get_node("DeployMarkerLayer") as DeployMarkerLayer
