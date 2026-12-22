class_name PlayerController
extends Node
## Turns the selection gestures of TouchInput into selection changes and Commands (ADR 0004
## section 5). It reads the view and the published snapshot (ADR 0012 section 3), afresh at each
## call and never kept, and never writes to the sim: an order leaves through `command_sink` as one
## Command that carries the sorted selection (ADR 0003), a MOVE to a ground point or an ATTACK on
## an enemy's id. A ground tap moves and does not fight, also out of a fight (P43c): the sim drops
## the units' targets and holds their fire until they arrive and stand idle again.
## A ground tap goes through the inverse projection (`IsoProjection.px_to_ground`, ADR 0023
## section 3), rounded to milli-tiles, so the sim only sees integers; a tap outside the map's
## diamond is a Command too, and the sim clamps its target.
## A tap acts at once. A double-tap on an own unit selects its type on screen, a box (a rect on the
## screen, over the units' projected positions) selects the own units inside it, and an empty box
## clears the selection (so does the bar's Deselect, `deselect`). Selection is not a Command, so it
## never reaches the sim. A unit that dies leaves the selection and the groups at once, inside
## `runner.ticked`, and the rings, the bar and the badges follow.
## A building (P115b, ADR 0019 section 3, ADR 0023 section 3) is picked after the units, on its
## silhouette (`Picker.pick_building`): a tap on an own or a shown enemy building selects it alone
## (an enemy one for its info only: it gets no order), the frame, the panel and the sidebar's tab
## follow `selection_changed`. A building never joins a box, a double-tap or "All army". With own
## units selected a tap on an enemy building attacks it, if the sim would take that attack
## (`PickSnapshot.is_targetable`: the view draws an enemy building for any seen cell of its
## footprint, the sim sees it at the cell under its position) and is a ground tap if not. An armed
## enemy building wins over an unarmed one in front of it where that one's picture is not, and over
## an enemy ground unit whose centre is further from the tap (row 269, `Picker.building_over_unit`).
## With a building selected enemy units do not count (`Picker.pick`), so a tap on one is a tap on
## the ground (ADR 0019 section 3's note of P26ak).
## With own units selected a tap on the ground moves them, and tankers alone (P87) HARVEST when the
## tap is on or near an oil or gas field (`OrderRules.near_field`, a fingertip of reach) and the
## sim would take the order (`OrderRules.ore_within`: ore left within the rules'
## `harvest_pick_milli` of the point); a dry field or a tap too far from the ore is a move. In a
## mixed match `ore_within` asks for cells of the selected tankers' own kinds (ADR 0061 section 5);
## the field itself is every kind's, so a tap on another kind's cell beside own ore harvests.
## With one own barracks or vehicle factory selected a tap on the ground sets that tab's rally
## point (RALLY), shows the flag at once (`rally_ordered`, which `RallyLayer` listens to) and buzzes
## lightly, and the building stays selected; with any other building selected, a Headquarters
## included, it lets go of the selection. "All army" and a box leave tankers out unless the box
## holds nothing else (`OrderRules`).
## While the Board, Unload or Mine aim is open (P265, P294, `carry_aim`) a tap on a unit picks the
## carrier to board (anything else is refused with no Command) or a tap on the ground sets the
## unload or mine point (an own unit or building is refused); nothing is selected, ordered or boxed.
## While the strike is being aimed (P112, `strike_aim.active`) a tap places its point on the ground
## and no gesture does anything else: nothing is selected, ordered or boxed.
## While placement mode is on (P86, `placement.active`) the gestures go to `placement` alone: a tap
## or a ghost drag moves the ghost, and nothing is selected, ordered or boxed.
## A double-tap on the ground (CTRL1) is a MOVE the second tap upgrades: the first tap moves at once
## (a single tap never waits for a second), and a second tap in the double-tap window and slop, on
## the ground again with the same own units still selected, sends one ATTACK_MOVE for them to its
## own point. The sim lets the later order replace the MOVE (`Sim._apply_point`), so the units
## march there and fight what they meet. Anything else a second tap lands on keeps its own rule.
## Each order shows its marker and the BoxOverlay follows a long-press and its box, both in the
## frame of the gesture. The selection rings follow `selection_changed` (wired in the scene).

## Emitted with the new `selection.selected` after every real change, and again when a tap lands on
## the one building that is selected already: the sidebar goes back to the tab it builds.
signal selection_changed(ids: PackedInt32Array)
## Emitted with every RALLY a ground tap sends: the tab it is for (a `World.Tab`) and the point as
## sent, in milli-tiles. `RallyLayer` shows the flag at once, before the sim has applied the order.
signal rally_ordered(tab: int, x: int, y: int)
## Emitted after every tap: the id of the own row it landed on (a double-tap's too), or -1 (the
## ground, an enemy, nothing). `UnitVoices` counts repeated taps on
## the same unit with it (UV1); a re-tap of the selected unit changes no selection, so
## `selection_changed` cannot tell.
signal unit_tapped(id: int)

@export var runner: MatchRunner
@export var unit_layer: UnitLayer
@export var building_layer: BuildingLayer  ## Without one no building can be picked.
@export var air_layer: AirLayer  ## Without one no aircraft can be picked (P244).
@export var camera: RtsCamera
@export var settings: InputSettings
@export var marker_layer: MoveMarkerLayer
@export var box_overlay: BoxOverlay
@export var group_column: GroupColumn
@export var strike_aim: StrikeAim  ## Without one there is no strike to aim.
@export var placement: PlacementController  ## Without one there is no placement mode.
@export var carry_aim: CarryAim  ## Without one there are no Board and Unload aims.
## The raised rock walls: a ground tap on a wall's top or face means the wall's cell (ADR 0053 A8).
@export var walls: WallLayer

## True while a DEPLOYED hands the selection to the new Headquarters (`_hand_over`, P862).
var handing_over: bool = false
var selection: SelectionModel = SelectionModel.new()
## Taps refused so far: an enemy none of the selected units can hit (P244). For the tests.
var refusals: int = 0
## Receives each Command. Tests replace it.
var command_sink: Callable = CommandQueue.submit
## Buzzes for the given ms when a group is assigned. Tests replace it.
var vibrate: Callable = Input.vibrate_handheld

## The selection the last ground tap moved, empty when the last tap sent no MOVE: a second tap
## upgrades only the MOVE it follows.
var _moved: PackedInt32Array = PackedInt32Array()
var _snap: PickSnapshot = PickSnapshot.new()
var _group_counts: PackedInt32Array = PackedInt32Array([0, 0, 0])  ## `_show_groups`' scratch.
var _found: PackedInt32Array = PackedInt32Array()  ## Scratch for the Picker's box queries.
var _dead: PackedInt32Array = PackedInt32Array()  ## Scratch for the ids a tick's events name.
var _boarded: PackedInt32Array = PackedInt32Array()  ## Scratch: the DIED records of flag 2.
var _hitters: PackedInt32Array = PackedInt32Array()  ## Scratch for the rows that can hit.
var _homing: PackedInt32Array = PackedInt32Array()  ## Scratch for `home`'s aircraft of one field.
var _fields: PackedInt32Array = PackedInt32Array()  ## Scratch for `home`'s airfields.
var _group: PackedInt32Array = PackedInt32Array()  ## Scratch: one Repair's or follow order's units.


func _init() -> void:
	selection.changed.connect(_on_selection_changed)


func _ready() -> void:
	if settings == null:
		settings = InputSettings.new()  # The script defaults are the ADR table.
	if runner != null:
		runner.ticked.connect(_on_ticked)
	if group_column != null:
		group_column.all_army_pressed.connect(select_all_army)
		group_column.group_tapped.connect(tap_group)
		group_column.group_assign_requested.connect(assign_group)
		group_column.save_requested.connect(save_group)


func handle_gesture(e: GestureEvent) -> void:
	if strike_aim != null and strike_aim.active:
		if e.kind == GestureEvent.Kind.TAP or e.kind == GestureEvent.Kind.DOUBLE_TAP:
			strike_aim.place(ground_at(camera.screen_to_world(e.position)))
		return
	if carry_aim != null and carry_aim.is_active():
		if e.kind == GestureEvent.Kind.TAP or e.kind == GestureEvent.Kind.DOUBLE_TAP:
			_carry_tap(e.position)
		return
	if placement != null and placement.active:
		placement.handle_gesture(e)
		return
	match e.kind:
		GestureEvent.Kind.TAP:
			_tap(e.position)
		GestureEvent.Kind.DOUBLE_TAP:
			_double_tap(e.position)
		GestureEvent.Kind.LONG_PRESS:
			box_overlay.show_anchor(e.position)
		GestureEvent.Kind.BOX_UPDATE:
			box_overlay.show_rect(e.rect)
		GestureEvent.Kind.BOX_CANCEL:
			box_overlay.hide_all()
		GestureEvent.Kind.BOX_END:
			box_overlay.hide_all()
			_refresh()
			Picker.own_in_rect(_snap, e.rect, _local_player(), _found)
			# No unit in the box: this clears the selection. Tankers join only a box of tankers.
			selection.set_ids(OrderRules.box_selection(runner.snapshot, _found))


## "All army": every own unit that can move, wherever it is, tankers left out (ADR 0004 section 5,
## ADR 0019 section 3).
func select_all_army() -> void:
	var snap: MatchSnapshot = runner.snapshot
	if snap != null:
		selection.set_ids(OrderRules.all_army(snap, _local_player()))


## The command bar's Deselect (ADR 0025 section 9): clears the selection, units or a building, own
## or an enemy's. No Command, nothing in the sim; it works during placement and the strike aim too.
func deselect() -> void:
	selection.clear()


## The command bar's Stop: one STOP with the selected units, with the light buzz. Nothing with a
## building or nothing selected. It is a HUD tap, not a map tap, so it works while a building is
## placed or a strike aimed too.
func stop() -> bool:
	if not _units_selected():
		return false
	command_sink.call(Command.stop(_local_player(), selection.selected))
	_buzz()
	return true


## The command bar's Hold (ADR 0037 section 15, P299): one STANCE with the selected units, hold
## position on (`hold`) or off, with the light buzz. Nothing with a building or nothing selected.
func hold(on: bool) -> bool:
	if not _units_selected():
		return false
	command_sink.call(Command.stance(_local_player(), selection.selected, on))
	_buzz()
	return true


## The command bar's Mend (ADR 0037 section 4): one MEND for the one own complete building selected,
## its repair switched on or off, with the light buzz. False when the selection is anything else.
func mend(on: bool) -> bool:
	var row: int = _order_row()
	if row < 0:
		return false
	command_sink.call(Command.mend(_local_player(), runner.snapshot.unit_id[row], on))
	_buzz()
	return true


## The command bar's Sell, its second tap (`SellArm`): one SELL for the one own complete building
## selected that has a price, with the buzz. False for any other selection. The sim refuses the
## Headquarters and a site as well.
func sell() -> bool:
	var row: int = _order_row()
	if row < 0 or not BuildingOrders.can_sell(runner.snapshot, row):
		return false
	command_sink.call(Command.sell(_local_player(), runner.snapshot.unit_id[row]))
	_buzz()
	return true


## The row of the one own complete building selected, -1 for any other selection.
func _order_row() -> int:
	return BuildingOrders.target(runner.snapshot, selection.selected, _local_player())


func _buzz() -> void:
	if HudPrefs.vibrates(settings):
		vibrate.call(settings.haptic_ms)


## Whether the selection is own units (not nothing, not a building): what Stop is for.
func units_selected() -> bool:
	return _units_selected()


## Selects the squads of group `slot` that are on the map; the ones aboard a carrier join again
## from the unload on (`_show_groups` counts only the ones on the map).
func tap_group(slot: int) -> void:
	var live: PackedInt32Array = _on_map(selection.group(slot))
	if not live.is_empty():
		selection.set_ids(live)


## Stores the selected units in group `slot` (a hold on it overwrites it), shows the count and
## buzzes. With no unit selected (nothing, or a building) it changes nothing and does not buzz: a
## finger resting on a group never wipes it.
func assign_group(slot: int) -> void:
	if not _units_selected():
		return
	selection.assign_group(slot)
	_show_groups()
	_buzz()


## "+": stores the selected units in the lowest free group, with the buzz. Nothing when all groups
## hold some (`assign_group` sees to the units).
func save_group() -> void:
	var slot: int = selection.lowest_free_group()
	if slot > 0:
		assign_group(slot)


func _tap(pos: Vector2, second: bool = false) -> void:
	var moved: PackedInt32Array = _moved
	_moved = PackedInt32Array()
	var units: bool = _units_selected()
	var hit: int = _pick(pos, units)
	var player: int = _local_player()
	var own: bool = hit >= 0 and _snap.owners[hit] == player
	var shape: int = -1
	if not own:
		var min_half: float = UiScale.dp(settings.hit_radius_dp)
		shape = Picker.pick_building(_snap, pos, player, units, min_half)
		if hit >= 0 and Picker.building_over_unit(_snap, shape, hit, pos, player):
			hit = -1  # The enemy gun beside the unit, not the unit.
	unit_tapped.emit(_snap.ids[hit] if own and not second else -1)
	if own:
		selection.set_ids(PackedInt32Array([_snap.ids[hit]]))
	elif hit >= 0:  # An enemy: only picked while own units are selected.
		_attack(
			_snap.ids[hit],
			_snap.screen_pos[hit] + Vector2(0.0, _snap.lift_of(hit)),
			_snap.type_index[hit]
		)
	else:
		var hostile: bool = shape >= 0 and units and _snap.building_owners[shape] != player
		if hostile and _snap.is_targetable(shape):
			_attack(
				_snap.building_ids[shape],
				_snap.building_centres[shape],
				_type_of(_snap.building_ids[shape])
			)
		elif shape >= 0 and not hostile:
			_select_building(_snap.building_ids[shape])
		elif units:
			_ground_tap(pos, second and moved == selection.selected)
		else:
			_building_ground_tap(pos)


## The ground point a tap at world px `world` means: a wall's cell where it is on a wall's top or
## face, the exact point on a plateau top or a ramp (`WallLayer.ground_at`), else the flat inverse
## projection. The placement ghost asks it too (ADR 0055 section 9).
func ground_at(world: Vector2) -> Vector2i:
	return walls.ground_at(world) if walls != null else IsoProjection.px_to_ground(world)


## A tap on the ground with own units selected (P87): tankers alone, on or near a field that has
## ore the sim would take, HARVEST there; everything else moves.
func _ground_tap(pos: Vector2, attack_move: bool = false) -> void:
	var world: Vector2 = camera.screen_to_world(pos)
	var ground: Vector2i = ground_at(world)
	var snap: MatchSnapshot = runner.snapshot
	var reach: float = UiScale.dp(settings.hit_radius_dp) / camera.zoom.x
	var kinds: int = OrderRules.tanker_kinds(snap, selection.selected)  # ADR 0061 section 5.
	if (
		OrderRules.only_tankers(snap, selection.selected)
		and OrderRules.near_field(snap, world, reach)
		and OrderRules.ore_within(snap, ground, _harvest_pick_milli(), kinds)
	):
		_harvest(ground.x, ground.y)
	elif attack_move:
		_attack_move(ground.x, ground.y)
	else:
		_move(ground.x, ground.y)
		_moved = selection.selected.duplicate()


## A tap on the ground with a building (or nothing) selected (P87, ADR 0019 section 3): an own
## barracks or vehicle factory alone gets the rally point there and stays selected; any other
## selection, a Headquarters or an enemy building included, is let go.
func _building_ground_tap(pos: Vector2) -> void:
	var building: int = OrderRules.rally_building(
		runner.snapshot, selection.selected, _local_player()
	)
	if building == 0:
		selection.clear()
		return
	var ground: Vector2i = ground_at(camera.screen_to_world(pos))
	command_sink.call(Command.rally(_local_player(), building, ground.x, ground.y))
	rally_ordered.emit(OrderRules.rally_tab(runner.snapshot, building), ground.x, ground.y)
	_buzz()


## Selects building `id` alone. The model does not fire for the building that is the selection
## already, so then the signal goes out by hand: the player may have opened another tab since, and
## a tap on the building takes the sidebar back to the one it builds. Every listener is idempotent.
func _select_building(id: int) -> void:
	var alone: PackedInt32Array = PackedInt32Array([id])
	if selection.selected == alone:
		selection_changed.emit(selection.selected)
	else:
		selection.set_ids(alone)


func _double_tap(pos: Vector2) -> void:
	var hit: int = _pick(pos, _units_selected())
	if hit < 0 or _snap.owners[hit] != _local_player():
		_tap(pos, true)  # Anywhere but on an own unit it is a plain tap; on the ground, a MOVE upgrade.
		return
	var on_screen: Rect2 = get_viewport().get_visible_rect()
	Picker.own_of_type_in_rect(_snap, _snap.type_index[hit], on_screen, _local_player(), _found)
	_found.append(_snap.ids[hit])  # The tapped unit counts, even with its centre off screen.
	selection.set_ids(_found)
	# Told after the selection: a type selection of more than this unit is a new choice and starts
	# the annoyed count again (`selection_changed`); a lone unit's double-tap is one more tap.
	unit_tapped.emit(_snap.ids[hit])


## Refreshes the snapshot and returns the Picker's index for `pos` (a World row), or -1. `units`:
## own units are selected, so an enemy unit can be picked.
func _pick(pos: Vector2, units: bool) -> int:
	_refresh()
	return Picker.pick(_snap, pos, _local_player(), units)


func _refresh() -> void:
	fill_pick(_snap)


## Fills `out` with what a tap reads: the ground units, the buildings and the flyers at their lifted
## hulls (P244).
func fill_pick(out: PickSnapshot) -> void:
	fill_unit_pick(out)
	if building_layer != null:
		building_layer.fill_pick_snapshot(out, camera)


## The units half of `fill_pick`, the ground units and the flyers, which allocates nothing: what
## `CarryControls` reads every frame for the ringed carrier's drawn place.
func fill_unit_pick(out: PickSnapshot) -> void:
	unit_layer.fill_pick_snapshot(out, UiScale.dp(settings.hit_radius_dp))
	if air_layer != null:
		air_layer.fill_pick_snapshot(out, camera, UiScale.dp(settings.hit_radius_dp))


## Whether the selection is units: any selection but the one building a tap on a building makes
## (it is alone, so its first id says).
func _units_selected() -> bool:
	if selection.selected.is_empty():
		return false
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	var row: int = -1 if snap == null else snap.index_of(selection.selected[0])
	return row < 0 or not WorldSort.is_building(snap, snap.type_index[row])


func _on_selection_changed() -> void:
	selection_changed.emit(selection.selected)
	_show_groups()  # "+" follows the selection.


## The units that died in the tick just published leave the selection and the groups. A change of
## the selection reaches the rings and the panel through `selection_changed`, in this frame, and
## the badges show the groups' new counts.
func _on_ticked(_tick: int) -> void:
	var events: PackedInt32Array = runner.snapshot.events
	if selection.locked != runner.snapshot.mission_locked_ids:
		selection.locked = runner.snapshot.mission_locked_ids
		if not selection.locked.is_empty():
			selection.set_ids(selection.selected)  # A row just locked leaves the selection.
	_dead.clear()
	_boarded.clear()
	var unloaded: bool = false
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.DEPLOYED:
			_hand_over(events, at)
		elif events[at] == World.Event.UNLOADED:
			unloaded = true
		elif events[at] != World.Event.DIED:
			continue
		elif events[at + Removal.DIED_FLAG_AT] == Removal.FLAG_BOARDED:
			_boarded.append(events[at + 1])  # Aboard a carrier: out of the live selection only.
		else:
			_dead.append(events[at + 1])
	selection.remove_ids(_dead)
	selection.drop_live(_boarded)
	if unloaded or not _dead.is_empty() or not _boarded.is_empty():
		_show_groups()  # A group counts the squads on the map: aboard ones leave, unloaded return.


## A DEPLOYED record (ADR 0063 section 8): a selected own vehicle hands its selection to the new
## Headquarters, as a tap on a producer does (`_select_building`), except that an open drawer keeps
## its tab (`handing_over`, read by `BuildSidebar.set_selected`: a card under the thumb must not
## change); a closed drawer's tab follows, and the drawer stays as it is. Only a vehicle selected
## alone hands over: one selected with other units leaves them selected (a building never joins a
## selection), and an unselected one changes nothing; its DIED record then only cleans the
## selection and the groups (`_dead`).
func _hand_over(events: PackedInt32Array, at: int) -> void:
	var alone: PackedInt32Array = PackedInt32Array([events[at + 1]])
	if events[at + 5] == _local_player() and selection.selected == alone:
		handing_over = true
		_select_building(events[at + 2])
		handing_over = false


## Tells the group column the counts of the groups and whether "+" can save (units are selected and
## a group is free).
func _show_groups() -> void:
	if group_column == null:
		return
	for slot: int in range(1, SelectionModel.GROUP_COUNT + 1):
		_group_counts[slot - 1] = _on_map(selection.group(slot)).size()
	var can_save: bool = selection.lowest_free_group() > 0 and _units_selected()
	group_column.show_groups(_group_counts, can_save)


## The ids of `ids` that are rows now: a squad aboard a carrier is not one.
func _on_map(ids: PackedInt32Array) -> PackedInt32Array:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null:
		return ids
	var live: PackedInt32Array = PackedInt32Array()
	for id: int in ids:
		if snap.index_of(id) >= 0:
			live.append(id)
	return live


## A tap with the Board, Unload or Mine aim open (P265, P294). Only own units and buildings are
## candidates: an
## enemy under the finger never steals the tap. Board rings the own carrier that can take squads (it
## wins over any other own unit the tap also hits; any other tap is refused with no Command).
## Unload and Mine refuse a tap on an own unit or building (a shake, no point) and set the point
## anywhere else.
func _carry_tap(pos: Vector2) -> void:
	_refresh()
	var snap: MatchSnapshot = runner.snapshot
	var player: int = _local_player()
	var carrier: int = 0  # The nearest own carrier with a free seat the tap hits.
	var carrier_d2: float = INF
	var own: bool = false  # An own unit or building lies under the finger.
	for index: int in _snap.size():
		var skip: bool = index < _snap.pickable.size() and _snap.pickable[index] == 0
		var d2: float = _snap.screen_pos[index].distance_squared_to(pos)
		if skip or _snap.owners[index] != player or d2 > _snap.radius_px[index] ** 2:
			continue
		own = true
		var row: int = snap.index_of(_snap.ids[index])
		if row >= 0 and d2 < carrier_d2 and CarryRules.can_take_squads(snap, row, player):
			carrier = _snap.ids[index]
			carrier_d2 = d2
	if carry_aim.mode == CarryAim.Mode.BOARD:
		carry_aim.pick_carrier(carrier)
		return
	var shape: int = Picker.pick_building(
		_snap, pos, player, false, UiScale.dp(settings.hit_radius_dp)
	)
	own = own or (shape >= 0 and _snap.building_owners[shape] == player)
	if own:
		carry_aim.refuse()
	else:
		carry_aim.place(ground_at(camera.screen_to_world(pos)))


## Move to a point in milli-tiles, with the chevrons. The units stop attacking and drive there in
## formation; on arrival they fire at enemies within weapon range without moving. The marker shows
## the point as ordered. Near a map edge the sim moves the formation inward by the largest unit
## radius, so the units stop that much off the marker.
func _move(target_x: int, target_y: int) -> void:
	command_sink.call(Command.move(_local_player(), selection.selected, target_x, target_y))
	marker_layer.show_attack_move(IsoProjection.ground_to_px(target_x, target_y))


## Attack-move to a point in milli-tiles, with the chevrons: the units march there and fight
## anything they meet on the way (CTRL1's double-tap). Replaces the MOVE the first tap sent.
func _attack_move(target_x: int, target_y: int) -> void:
	command_sink.call(Command.attack_move(_local_player(), selection.selected, target_x, target_y))
	marker_layer.show_attack_move(IsoProjection.ground_to_px(target_x, target_y))


## `harvest_pick_milli` of the match's rules, how far from a HARVEST's point the sim looks for ore
## (the scenario's rules, or the script defaults when it has none, as the ground layer reads them).
func _harvest_pick_milli() -> int:
	var rules: RulesDef = runner.scenario.rules if runner.scenario != null else null
	return (rules if rules != null else RulesDef.new()).harvest_pick_milli


## Send the selected tankers to the field at a point in milli-tiles, with the same chevrons. The sim
## takes the ore nearest the point; `_ground_tap` has seen to it that there is some in reach.
func _harvest(target_x: int, target_y: int) -> void:
	command_sink.call(Command.harvest(_local_player(), selection.selected, target_x, target_y))
	marker_layer.show_attack_move(IsoProjection.ground_to_px(target_x, target_y))


## The minimap's hold (P88b, ADR 0019 section 4): the MOVE a ground tap sends, with its marker, to
## `ground` (milli-tiles), and the buzz of a long-press. The point is sent and drawn as given, so
## a caller keeps it inside the map (the minimap sends the point its camera jump went to). Only
## own units take it: with nothing or a building selected, or while a strike is aimed or a building
## is placed (nothing is ordered then), it sends nothing. True when it sent the MOVE.
func move_selected_to(ground: Vector2i) -> bool:
	var aiming: bool = strike_aim != null and strike_aim.active
	var placing: bool = placement != null and placement.active
	if aiming or placing or not _units_selected():
		return false
	_move(ground.x, ground.y)
	_buzz()
	return true


## Attack the enemy with id `target`, drawn at `at` on the screen (base px). The sim takes the order
## only if the target is still a valid enemy there. The diamond marks it where it is drawn.
## Only the selected units that can hit a target of type `target_type` get the order (P244, ADR 0036
## section 5); when none can, nothing is sent: a short shake of the mark and the selection is kept.
func _attack(target: int, at: Vector2, target_type: int) -> void:
	var snap: MatchSnapshot = runner.snapshot
	OrderRules.hitters(snap, selection.selected, target_type, _hitters)
	if _hitters.is_empty():
		refusals += 1
		marker_layer.show_refused(camera.screen_to_world(at))
		return
	command_sink.call(Command.attack(_local_player(), _hitters.duplicate(), target))
	var at_row: int = snap.index_of(target)
	OrderRules.followers(snap, selection.selected, _group)
	if at_row >= 0 and not _group.is_empty():  # Medics follow the army (ADR 0037 section 6).
		var player: int = _local_player()
		command_sink.call(
			Command.attack_move(player, _group.duplicate(), snap.pos_x[at_row], snap.pos_y[at_row])
		)
	marker_layer.show_target(camera.screen_to_world(at))


## The type index of unit or building `id`, -1 when it is gone.
func _type_of(id: int) -> int:
	var row: int = runner.snapshot.index_of(id)
	return -1 if row < 0 else runner.snapshot.type_index[row]


## The command bar's Home (ADR 0036 section 12): each selected own aircraft flies to its own
## airfield's pad, one REPAIR to each airfield with its aircraft, with the buzz. An aircraft with no
## airfield is left out; false when none is sent.
func home() -> bool:
	var snap: MatchSnapshot = runner.snapshot
	var player: int = _local_player()
	OrderRules.home_fields(snap, selection.selected, player, _fields)
	for field: int in _fields:
		_homing.clear()  # The aircraft homed at this field.
		for id: int in selection.selected:
			var row: int = snap.index_of(id)
			if (
				row >= 0
				and OrderRules.is_own_aircraft(snap, id, player)
				and snap.home[row] == field
			):
				_homing.append(id)
		command_sink.call(Command.repair(player, _homing.duplicate(), field))
	if _fields.is_empty():
		return false
	_buzz()
	return true


## The command bar's Repair (ADR 0037 section 9): the selected damaged own ground units a repair
## building serves go to the nearest such building with one REPAIR, with the buzz. Units it does not
## serve are left out; false when none is sent.
func repair() -> bool:
	var player: int = _local_player()
	var building: int = RepairRules.plan(runner.snapshot, selection.selected, player, _group)
	if building <= 0:
		return false
	command_sink.call(Command.repair(player, _group.duplicate(), building))
	_buzz()
	return true


func _local_player() -> int:
	return runner.scenario.local_player
