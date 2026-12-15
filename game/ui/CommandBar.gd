class_name CommandBar
extends Control
## The command bar (ADR 0025 section 9, plan P122): bottom left (upright too) while something is
## selected. From its start: one column with Stop above Deselect (56 x 48 dp each, `glyph_deselect`
## over "CLEAR"; without Stop, Deselect keeps the bottom place), the selection
## chips (one per selected type while they fit in the bar's room: the type's item card, "xN" for
## units (a building shows no name, its health bar under its card; Michael, 2026-11-18, P310), then
## a "+N" chip for the types left out; an enemy building's chip wears P115b's look: amber corner
## brackets round its picture and an amber health bar with a notch in its top edge) and the orders
## the game has, from `ORDERS`: each is `for` units (Stop) or for
## one own complete building (Mend, Sell); Home (P244) is for units with an aircraft that has an
## airfield and sends one REPAIR to each airfield the aircraft are homed at
## (`PlayerController.home`); Repair (P282, P282b) shows for ground units a complete own repair
## building serves, dimmed and not tappable while none is damaged, and sends one REPAIR to the
## nearest (`RepairRules`, `PlayerController.repair`), beside Home in a mixed selection. Orders
## that do not fit in the bar's room beside BUILD wrap into a second row (`OrderFlow`, at most two
## rows, 2 x 48 dp: the bar is 106 dp high, P581) and never run under BUILD or scroll; a
## button never shrinks below 56 x 48 dp. Board
## (squads selected, an own carrier on the map with a free seat) and Unload (a loaded carrier
## selected) and Mine (minelayers selected; its word is "n/cap", dim at the cap) are order aims
## (`CarryAim`, P265, P294): a tap starts the aim, a second tap on the lit button ends it, and the
## slot stays frozen while it runs. A carrier's chip shows its seats as pips, filled for each squad
## aboard. Deploy (an own HQ vehicle not setting up, `DeployOrder`) starts or ends the deploy aim
## (`DeployAim.toggle`, placement's deploy mode) and is lit while that aim runs; a contact of
## `long_press_ms` or more on it does nothing (ADR 0063 section 8, P861b). A setting-up vehicle's
## chip wears `DeployRing`.
## A row that adds an order adds an `ORDERS` entry with its `for`, its glyph and its HOW_TO_PLAY
## line, and one arm of `_order` (the tap) and, for a building order, one of `_building_order`
## (whether it shows, and its state); `_sync_toggle` and `_fix_width(id)` serve a lit order and a
## button with a changing word. There is no Attack button (ADR 0025 answer 4).
## Look (P610): every key and order button wears the `OrderButton` plate (raised, 1 px edge;
## pressed, hover and dim states), its word `OrderWord` (14 sp, the floor; the glyph stays 22 dp
## and the buttons keep P581's sizes), and a lit toggle the green `OrderLit` plate. Mend has
## `glyph_mend`.
## The bar is view and input state: Deselect sends no Command (`PlayerController.deselect`), Stop
## sends one STOP (`PlayerController.stop`). Mend (a toggle, lit while the building mends, one MEND)
## and Sell show for one own complete building (`BuildingOrders.target`; Sell only for one with a
## price); Mend is dimmed and does nothing at full health with the switch off. Sell is a two-tap
## order (`SellArm`, P272): the first tap arms it (amber, "+N", the refund now,
## `Production.sale_refund`), the second one, pressed from `sell_arm_min_ms` after the first's
## release and before `sell_confirm_ms`, sends one SELL. A contact of `long_press_ms` or more is a
## hold, no tap: it disarms and sends nothing. Any other touch, a turn of the phone or the window
## running out disarms it. The player's last production building asks first on the question card
## ("Selling it loses the match", Keep or Sell), which closes with its building, the match end,
## a tap outside or a turn. The Sell button keeps a fixed width sized for the widest "+N".
## Its slot (shown or not) follows the selection, except while placement or the strike aim run: it
## keeps the slot it had when the mode began, as an empty plate when the selection empties, and its
## width, so nothing beside it moves under the thumb (ADR 0025 section 1). The slot and the bar's
## content width go to `HudState.set_bar`; the parts that stand by the bar (the group column's
## foot, the full map) read them through the state. BUILD and the strike button do not.
## Its rect is `HudCorners.BAR`, taken on every change and every resize. `mirror` flips it and its
## content (left-handed mode, Phase 5).

signal order_pressed(id: StringName)

const GLYPH_ART: String = "res://assets/art/svg/icons/glyph_%s.svg"
## The chips and "+N" share the order buttons' plate and height (P299, Michael 2026-12-14): one
## design and one height for the whole bar. Inside a chip: the picture and the count in a line, the
## health bar a thin line under them, all within `CHIP_PAD_DP` of the plate's edge.
const CARD_DP: float = 30.0
const CHIP_H_DP: float = 48.0  ## A chip's height (and the "+N" plate's): an order button's.
const CHIP_PAD_DP: Vector2 = Vector2(4.0, 3.0)  ## Inside the plate, across and down.
const CHIP_GAP_DP: float = 2.0  ## Between the picture's line and the health line.
const KEY_DP: Vector2 = Vector2(56.0, 48.0)  ## Stop and Deselect, stacked: Stop above Clear.
const ORDER_DP: Vector2 = Vector2(56.0, 48.0)  ## An order button's least size.
const GLYPH_DP: float = 22.0
const ORDER_ROWS: int = 2  ## The rows of orders the bar's height holds (2 x 48 dp and a gap).
const HEALTH_DP: Vector2 = Vector2(30.0, 3.0)  ## The chip's health: a thin line in the plate.
const PIP_DP: float = 8.0  ## A passenger pip: a square, filled for a squad aboard, else an outline.
const PIP_GAP_DP: float = 3.0
const SHAKE_DP: float = 6.0  ## How far a refused Board shakes its face, and for how long a step.
const SHAKE_S: float = 0.05
const PIPS_MAX: int = 8  ## The most pips a chip shows (a fleet's seats are summed).
const SHIELD_DP: float = 14.0  ## The chip's hold shield, on the card's top right (P299).
## Below this safe width (dp) a unit chip takes its compact form: the count on its picture and the
## health bar under it, as a building's chip (Michael 2026-12-14, P299 option B).
const COMPACT_BELOW_DP: float = 400.0
const BADGE: StringName = &"PowerNumber"  ## The compact chip's count: white with a dark edge.
const BADGE_EDGE_DP: float = 3.0
## Ticks a Hold tap's state stands for the snapshot that has not caught up (P299): the command's
## landing tick and the worker's one tick behind, with room; a dropped STANCE shows after it.
const HOLD_PENDING_TICKS: int = 3
## The most order rows: a third only where two do not fit beside the keys (P299).
const ORDER_ROWS_MAX: int = 3
const SHIELD_ART: String = "res://assets/art/svg/icons/glyph_hold.svg"
const LABEL_MAX_DP: float = 140.0  ## The most a count may ask of the bar.
const CAPTION: StringName = &"OrderWord"  ## A button's word, 14 sp (P610).
const PLATE: StringName = &"OrderButton"  ## A button's plate: raised at rest.
const NUMBER: StringName = &"NumberLabel"
const CHIP: StringName = &"OrderChip"  ## The order buttons' plate at rest, as a panel.
const ENEMY_BAR: StringName = &"EnemyHealth"  ## The amber health bar of an enemy building.
const FRAME: StringName = &"SelectionFrame"  ## The theme type of the brackets' and notch colours.
## The orders, in the bar's order: id, glyph, word, and what it is `for`: &"units" (Stop; Hold, a
## toggle lit while every selected unit holds position, P299), &"air" (units
## with an aircraft that has an airfield to go to), &"repair" (ground units a repair building
## serves; dim while none is damaged), &"building", &"squads" (Board) or &"carrier"
## (Unload) or &"layers" (Mine: its word is the laid mines over the cap, "7/12"; dim at the cap) or
## &"deployer" (Deploy, `DeployOrder`).
const ORDERS: Array[Dictionary] = [
	{"id": &"stop", "glyph": "stop", "label": "STOP", "for": &"units"},
	{"id": &"hold", "glyph": "hold", "label": "HOLD", "for": &"units"},
	{"id": &"home", "glyph": "home", "label": "HOME", "for": &"air"},
	{"id": &"repair", "glyph": "repair", "label": "REPAIR", "for": &"repair"},
	{"id": &"board", "glyph": "board", "label": "BOARD", "for": &"squads"},
	{"id": &"unload", "glyph": "unload", "label": "UNLOAD", "for": &"carrier"},
	{"id": &"mine", "glyph": "mine", "label": "MINE", "for": &"layers"},
	{"id": &"deploy", "glyph": "deploy", "label": "DEPLOY", "for": &"deployer"},
	{"id": &"mend", "glyph": "mend", "label": "MEND", "for": &"building"},
	{"id": &"sell", "glyph": "sell", "label": "SELL", "for": &"building"},
]
const WARN_CAPTION: StringName = &"OrderWordWarn"  ## The armed Sell's amber "+N" (18 sp).
const LIT_CAPTION: StringName = &"OrderWordOn"  ## A lit order's green word and glyph.
const DIM_CAPTION: StringName = &"OrderWordDim"  ## A disabled order's grey word and glyph.
const LIT_PLATE: StringName = &"OrderLit"  ## A lit toggle's plate: filled, with a thick edge.
const SELL_PAD_DP: float = 8.0  ## Either side of a button's widest word.

@export var runner: MatchRunner
@export var controller: PlayerController
@export var feed: HudStateFeed
@export var safe_area: SafeAreaMargin
@export var placement: PlacementController
@export var strike_aim: StrikeAim
@export var carry_aim: CarryAim  ## The Board and Unload aims; without one the two never show.
@export var build_button: BuildButton  ## Its Ready chip narrows the landscape room.
@export var building_layer: BuildingLayer  ## An enemy building the fog hides shows no health.
## The question for selling the player's last producer (the pause menu's confirm look, P272).
@export var sell_card: ConfirmDialog
var mirror: bool = false
var shakes: int = 0  ## Refused Board taps shown, for the tests.
## Returns the time in ms. Tests replace it.
var clock: Callable = Time.get_ticks_msec

var _row: HBoxContainer = HBoxContainer.new()
var _clear: Button = Button.new()
var _chips: Array[SelectionChip] = []  ## One per selected type; the first from the start.
var _types: int = 0  ## The selected types, the first `_types` of `_chips` hold one.
var _more_chip: PanelContainer = PanelContainer.new()  ## "+N": the types the bar has no room for.
var _more: Label = Label.new()
var _keys: VBoxContainer = VBoxContainer.new()  ## Stop above Clear: one column.
var _orders: OrderFlow = OrderFlow.new()  ## The other orders; a second row when one does not fit.
var _buttons: Dictionary[StringName, Button] = {}
var _has: bool = false  ## Something is selected.
var _frozen: bool = false  ## A mode runs: the slot is `_held`.
var _held: bool = false
var _held_px: float = 0.0  ## The bar's width as the mode began: the room while it runs.
var _slot: bool = false  ## The bar holds its place (shown or an empty plate).
var _publish_queued: bool = false
var _tall: bool = true  ## The bar is tall: Stop shows or the orders take a second row.
var _held_tall: bool = true  ## `_tall` as the mode began: the height holds like the width.
var _published_tall: bool = true
var _bar_rows: int = ORDER_ROWS  ## The order rows the tall bar holds: 2, or 3 where 2 do not fit.
var _held_rows: int = ORDER_ROWS
var _published_rows: int = ORDER_ROWS
var _published: float = 0.0  ## The content width last told to the state, dp.
var _arm: SellArm = SellArm.new()
var _wide: Dictionary[StringName, Array] = {}  ## Order id -> [caption, widest word].
var _widest_serial: int = -1  ## match_serial the Sell width was worked out for.
var _refund_shown: int = -1  ## The refund the armed Sell shows, -1 when it shows "SELL".
var _down_ms: int = 0  ## When the finger last went down on Sell.
var _deploy_down_ms: int = -1  ## When the finger went down on Deploy; -1 for no contact.
var _sell_down_now: bool = false  ## A finger is down on Sell: its arm does not lapse under it.
var _card_id: int = -1  ## The building the question card asked about, -1 for none.
var _portrait: bool = false  ## The window's orientation at the last resize.
var _air: bool = false  ## A selected aircraft has an own airfield to go to: Home shows.
var _fields: PackedInt32Array = PackedInt32Array()  ## Scratch for that test.
var _repair: bool = false  ## A repair building serves a selected ground unit: Repair shows.
var _repair_ready: bool = false  ## ... and one of those units is damaged: Repair is tappable.
var _served: PackedInt32Array = PackedInt32Array()  ## Scratch for that test.
var _mine_shown: Vector2i = Vector2i(-1, -1)  ## The "n/cap" the Mine word shows.
var _hold_pending: int = -1  ## The state the last Hold tap asked for (1 hold, 0 normal), -1: none.
var _hold_tick: int = 0  ## The snapshot's tick at that tap.
var _hold_ids: PackedInt32Array = PackedInt32Array()  ## The selection it was for.


## What the selection holds of one type, for `_fill`.
class Group:
	extends RefCounted

	var type: int = 0
	var count: int = 0
	var hp: int = 0
	var max_hp: int = 0
	var row: int = 0  ## The first row of the type.
	var building: bool = false
	var fogged: bool = false  ## A building the fog hides: its health is not told.
	var seats: int = 0  ## A carrier type: the seats of the selected carriers, summed.
	var aboard: int = 0  ## And the squads aboard them.
	var ring: int = -1  ## The most set-up progress of an own row of the type, -1 for none.
	var held: int = 0  ## Own units of the type that hold position (P299).
	var holdable: int = 0  ## Own units of the type a STANCE reaches (not one setting up).


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # The gaps belong to the map; the parts below stop.
	visible = false
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_build_clear()
	_build_more()
	_chip_for(0)  # The first chip stands from the start, the others when a selection needs them.
	_orders.name = "Orders"
	_orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orders.size_flags_vertical = Control.SIZE_SHRINK_END
	_row.add_child(_orders)
	for order: Dictionary in ORDERS:
		_add_order(order)
	_buttons[&"mend"].toggle_mode = true  # Lit (pressed) while the building mends.
	_buttons[&"hold"].toggle_mode = true  # Lit while every selected unit holds (P299).
	_buttons[&"board"].toggle_mode = true  # Lit while its aim is open.
	_buttons[&"unload"].toggle_mode = true
	_buttons[&"mine"].toggle_mode = true
	_buttons[&"deploy"].toggle_mode = true  # Lit while the deploy aim runs.
	_buttons[&"deploy"].button_down.connect(func() -> void: _deploy_down_ms = int(clock.call()))
	_buttons[&"deploy"].button_up.connect(func() -> void: _deploy_down_ms = -1)  # After `pressed`.
	_buttons[&"sell"].button_down.connect(_sell_down)
	_buttons[&"sell"].button_up.connect(func() -> void: _sell_down_now = false)
	if sell_card != null:
		sell_card.confirmed.connect(_sell_confirmed)
		runner.match_ended.connect(func(_winner: int) -> void: sell_card.close())
	set_process(false)  # Only while an order runs a timer (`_needs_process`).
	_clear.pressed.connect(func() -> void: controller.deselect())
	controller.selection_changed.connect(_on_selection)
	runner.ticked.connect(_on_ticked)
	if placement != null:
		placement.changed.connect(_update_slot)
		placement.changed.connect(_sync_deploy)
	if strike_aim != null:
		strike_aim.changed.connect(_update_slot)
	if carry_aim != null:
		carry_aim.changed.connect(_on_carry_changed)
		carry_aim.refused.connect(_shake_order)
	if build_button != null:
		build_button.ready_changed.connect(place)
	feed.state.changed.connect(_on_state_changed)
	_row.minimum_size_changed.connect(_queue_publish)
	_orders.minimum_size_changed.connect(_queue_publish)
	get_viewport().size_changed.connect(_apply_dp)
	get_viewport().size_changed.connect(_on_turn)
	_portrait = HudLayout.is_portrait()
	_apply_dp()
	_on_selection(controller.selection.selected)


## Whether the bar holds its place now: shown, or an empty plate kept by a mode.
func has_slot() -> bool:
	return _slot


## The order button `id`, or null.
func order_button(id: StringName) -> Button:
	return _buttons.get(id)


func _build_clear() -> void:
	_clear.name = "Deselect"
	_clear.focus_mode = Control.FOCUS_NONE
	_face(_clear, "deselect", "CLEAR")
	_keys.name = "Keys"
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.size_flags_vertical = Control.SIZE_SHRINK_END  # Clear keeps its place without Stop.
	_keys.alignment = BoxContainer.ALIGNMENT_END
	_keys.add_child(_clear)
	_row.add_child(_keys)


func _add_order(order: Dictionary) -> void:
	var button: Button = Button.new()
	var id: StringName = order["id"]
	button.name = str(id).capitalize()
	button.focus_mode = Control.FOCUS_NONE
	_face(button, order["glyph"], order["label"])
	button.pressed.connect(
		func() -> void:
			order_pressed.emit(id)
			_order(id)
	)
	if id == &"stop":
		_keys.add_child(button)
		_keys.move_child(button, 0)  # Above Clear.
	else:
		_orders.add_child(button)
	_buttons[id] = button


## What a tap on order `id` does.
func _order(id: StringName) -> void:
	match id:
		&"stop":
			controller.stop()
		&"home":
			controller.home()
		&"repair":
			controller.repair()
		&"hold":  # All to hold, or all to normal when all already hold (one STANCE).
			var snap: MatchSnapshot = runner.snapshot
			var ids: PackedInt32Array = controller.selection.selected
			var on: bool = not OrderRules.holds(snap, ids, _local())
			if _hold_pending >= 0 and ids == _hold_ids:  # The snapshot is still behind the tap.
				on = _hold_pending == 0
			if controller.hold(on):
				_hold_pending = int(on)
				_hold_tick = snap.tick
				_hold_ids = ids.duplicate()
			_fill(ids)
		&"board":
			if carry_aim != null and not carry_aim.toggle(CarryAim.Mode.BOARD):
				_on_carry_changed()  # A refused start must not leave the toggle lit.
		&"unload":
			if carry_aim != null and not carry_aim.toggle(CarryAim.Mode.UNLOAD):
				_on_carry_changed()
		&"mine":
			if carry_aim != null and not carry_aim.toggle(CarryAim.Mode.MINE):
				_on_carry_changed()
		&"mend":
			var snap: MatchSnapshot = runner.snapshot
			var row: int = BuildingOrders.target(snap, controller.selection.selected, _local())
			var on: bool = row >= 0 and BuildingOrders.mending(snap, row)
			if row >= 0 and (on or BuildingOrders.can_mend(snap, row)):
				controller.mend(not on)
		&"sell":
			_sell_pressed()
		&"deploy":
			var held: int = int(clock.call()) - _deploy_down_ms if _deploy_down_ms >= 0 else 0
			_deploy_down_ms = -1
			if held < controller.settings.long_press_ms:
				DeployAim.toggle(placement, controller.selection.selected)
			_sync_deploy()  # A hold does nothing, and the toggle shows the aim, not the release.


func _sell_down() -> void:
	_down_ms = int(clock.call())
	_sell_down_now = true


## The Sell button, on release: a contact of `long_press_ms` or more is a hold and disarms; a tap
## arms, or sends (or asks first, for the last producer).
func _sell_pressed() -> void:
	var snap: MatchSnapshot = runner.snapshot
	var row: int = BuildingOrders.target(snap, controller.selection.selected, _local())
	if row < 0 or not BuildingOrders.can_sell(snap, row):
		return
	var now: int = int(clock.call())
	var settings: InputSettings = controller.settings
	if now - _down_ms >= settings.long_press_ms:
		_disarm()  # A resting thumb is no tap: it never arms and never sells.
		return
	var id: int = snap.unit_id[row]
	var result: SellArm.Result = _arm.press(
		id, _down_ms, now, settings.sell_arm_min_ms, settings.sell_confirm_ms
	)
	if result == SellArm.Result.SEND:
		if sell_card != null and BuildingOrders.is_last_producer(snap, row, _local()):
			_card_id = id
			sell_card.open()  # Only its Sell sends; Keep, a tap outside or a turn closes it.
		else:
			controller.sell()
	_sync_sell(snap, row)
	set_process(_needs_process())


## The card's Sell: only for the building it asked about.
func _sell_confirmed() -> void:
	var row: int = BuildingOrders.target(runner.snapshot, controller.selection.selected, _local())
	if row >= 0 and runner.snapshot.unit_id[row] == _card_id:
		controller.sell()
	_card_id = -1


## Any other touch disarms Sell: a press that is not on the Sell button. The event goes on.
func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null or not touch.pressed or not _arm.is_armed():
		return
	var sell: Button = _buttons[&"sell"]
	if not (sell.is_visible_in_tree() and sell.get_global_rect().has_point(touch.position)):
		_disarm()


func _process(_delta: float) -> void:
	if not _sell_down_now and _arm.expired(int(clock.call()), controller.settings.sell_confirm_ms):
		_disarm()


## A turn of the phone disarms Sell and closes its question with nothing sent.
func _on_turn() -> void:
	var portrait: bool = HudLayout.is_portrait()
	if portrait == _portrait:
		return
	_portrait = portrait
	_disarm()
	if sell_card != null:
		sell_card.close()
		_card_id = -1


func _disarm() -> void:
	_arm.disarm()
	_fill(controller.selection.selected)


func _local() -> int:
	return 1 if runner == null else FogLayer.local_player_of(runner)


## A glyph over a word on a button; the faces ignore touches, the button takes them.
func _face(button: Button, glyph: String, word: String) -> void:
	button.theme_type_variation = PLATE
	var face: VBoxContainer = VBoxContainer.new()
	face.name = "Face"
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon: TextureRect = TextureRect.new()
	icon.name = "Glyph"
	icon.texture = load(GLYPH_ART % glyph)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(icon)
	var text: Label = Label.new()
	text.name = "Word"
	text.text = word
	text.theme_type_variation = CAPTION
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(text)
	button.add_child(face)


## The "+N" plate (the type chips are made when a selection first needs them, `_chip_for`).
func _build_more() -> void:
	_more_chip.name = "More"
	_more_chip.theme_type_variation = CHIP
	_more_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_more_chip.size_flags_vertical = Control.SIZE_SHRINK_END  # As a chip: not the bar's height.
	_more_chip.visible = false
	_more.name = "Number"
	_more.theme_type_variation = NUMBER
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_more_chip.add_child(_more)
	_row.add_child(_more_chip)
	_more_chip.minimum_size_changed.connect(_queue_publish)


## Chip `index` (a `SelectionChip`), made (after the chips before it, before "+N") when the
## selection first has that many types. The first is named "Chip", the others "Chip1", "Chip2"...
func _chip_for(index: int) -> SelectionChip:
	while _chips.size() <= index:
		var chip: SelectionChip = SelectionChip.new()
		chip.name = "Chip" if _chips.is_empty() else "Chip%d" % _chips.size()
		chip.visible = false
		chip.minimum_size_changed.connect(_queue_publish)
		_row.add_child(chip)
		chip.apply_dp()
		_row.move_child(chip, 1 + _chips.size())  # After Deselect and the chips before it.
		_chips.append(chip)
	return _chips[index]


## Sizes are dp, so they follow a resize.
func _apply_dp() -> void:
	_row.add_theme_constant_override("separation", roundi(UiScale.dp(HudCorners.GAP_DP)))
	_keys.add_theme_constant_override("separation", roundi(UiScale.dp(HudCorners.GAP_DP)))
	_orders.gap = roundf(UiScale.dp(HudCorners.GAP_DP))
	_clear.custom_minimum_size = UiScale.dp_vec(KEY_DP.x, KEY_DP.y)
	_more_chip.custom_minimum_size = UiScale.dp_vec(0.0, CHIP_H_DP)
	for chip: SelectionChip in _chips:
		chip.apply_dp()
	for button: Button in _buttons.values():
		button.custom_minimum_size = UiScale.dp_vec(ORDER_DP.x, ORDER_DP.y)
	_buttons[&"stop"].custom_minimum_size = UiScale.dp_vec(KEY_DP.x, KEY_DP.y)
	for button: Button in [_clear] + _buttons.values():
		var icon: Control = button.get_node("Face/Glyph")
		icon.custom_minimum_size = UiScale.dp_vec(GLYPH_DP, GLYPH_DP)
	for id: StringName in _buttons:
		_fix_width(id)
	place()


func _on_selection(ids: PackedInt32Array) -> void:
	_has = not ids.is_empty()
	_fill(ids)
	_update_slot()


func _on_ticked(_tick: int) -> void:
	if visible and _has:
		_fill(controller.selection.selected)


## Writes the chips and the order list for `ids` (texts only when they change).
func _fill(ids: PackedInt32Array) -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	var units: bool = controller.units_selected()
	var groups: Dictionary[int, Group] = {}  # Type index -> what is selected of it, first seen first.
	if snap != null:
		for id: int in ids:
			var row: int = snap.index_of(id)
			if row < 0:
				continue
			var type: int = snap.type_index[row]
			var group: Group = groups.get(type)
			if group == null:
				group = Group.new()
				group.type = type
				group.row = row
				group.building = WorldSort.is_building(snap, type)
				groups[type] = group
			group.count += 1
			if CarryRules.is_carrier_type(snap, type):
				group.seats += snap.type_carry_slots[type]
				group.aboard += CarryRules.aboard(snap, id)
			group.ring = maxi(group.ring, DeployOrder.progress(snap, row, _local()))
			var holdable: bool = (
				snap.owner[row] == _local() and not DeployOrder.is_setting_up(snap, row)
			)
			if holdable:  # An HQ vehicle setting up takes no STANCE: it never counts (P299).
				group.holdable += 1
				if row < snap.stance.size() and snap.stance[row] == 1:
					group.held += 1
			group.hp += snap.hp[row]
			group.max_hp += snap.type_max_hp[type]
			if group.building and building_layer != null and not building_layer.is_shown(row):
				group.fogged = true
	var local: int = _local()
	var row: int = BuildingOrders.target(snap, ids, local)
	_fields.clear()
	if snap != null:  # Home shows while an aircraft can go: it has an own airfield (REPAIR's rows).
		OrderRules.home_fields(snap, ids, local, _fields)
	_air = not _fields.is_empty()
	_repair_ready = snap != null and RepairRules.plan(snap, ids, local, _served) > 0
	_repair = _repair_ready or (units and snap != null and RepairRules.any_served(snap, ids, local))
	_sync_orders(snap, units and not groups.is_empty(), row, ids)
	var fit: bool = groups.size() != _types
	_types = groups.size()
	var index: int = 0
	for group: Group in groups.values():
		var chip: SelectionChip = _chip_for(index)
		var before: String = chip.label.text
		chip.show_type(snap, group, group.building and snap.owner[group.row] != local, _compact())
		fit = fit or before != chip.label.text
		index += 1
	if fit:
		_fit_chips()


## Shows each order that acts on the selection (`units_ok` for a unit order, `row` the one own
## complete building for a building order) and brings its state up to date.
func _sync_orders(snap: MatchSnapshot, units_ok: bool, row: int, ids: PackedInt32Array) -> void:
	for order: Dictionary in ORDERS:
		var id: StringName = order["id"]
		var shown: bool = units_ok and (_air or order["for"] != &"air")
		if order["for"] == &"repair":
			shown = units_ok and _repair
		if order["for"] == &"building":
			shown = row >= 0 and _building_order(id, snap, row)
		elif order["for"] == &"squads" or order["for"] == &"carrier":
			shown = units_ok and _carry_order(id, snap, ids)
		elif order["for"] == &"layers":
			shown = units_ok and _mine_order(snap, ids)
		elif order["for"] == &"deployer":
			shown = DeployOrder.shows(snap, ids, _local())
			_sync_deploy()
		_buttons[id].visible = shown
		if id == &"hold" and shown:
			_sync_toggle(_buttons[id], _hold_lit(snap, ids), true)
		if order["for"] == &"repair":
			_sync_toggle(_buttons[id], false, _repair_ready)  # Dim, like Mend at full health.
	if _frozen:
		_wait_in_mode()
	if not _buttons[&"sell"].visible:
		_arm.disarm()  # The selection moved off the building: nothing is armed any more.
		_refund_shown = -1
		(_buttons[&"sell"].get_node("Face/Word") as Label).text = "SELL"
	var card_stale: bool = row < 0 or snap == null or snap.unit_id[row] != _card_id
	if sell_card != null and sell_card.visible and card_stale:
		sell_card.close()  # Its building left the selection: the question is void.
	set_process(_needs_process())


## While a mode runs the bar keeps the room it had as the mode began. An order that would not fit
## it beside the keys, in the rows the bar held then, waits until the mode ends (P299, the lead
## 2026-12-14): the last ones first. On a narrow upright phone that is Hold in the strike aim.
## Stop (in the keys) and the mode's own order (`_mode_order`) never wait; a lit Hold does.
func _wait_in_mode() -> void:
	var gap: float = roundf(UiScale.dp(HudCorners.GAP_DP))
	var room: float = _room() - _keys.get_combined_minimum_size().x - gap
	for index: int in range(ORDERS.size() - 1, -1, -1):
		if _orders.width_for_rows(_held_rows) <= room:  # The rows the frozen bar holds.
			return
		var id: StringName = ORDERS[index]["id"]
		var button: Button = _buttons[id]
		if button.visible and id != &"stop" and id != _mode_order():
			button.visible = false


## Hold's lit state: the snapshot's, or the last tap's while the snapshot has not caught up (a
## STANCE lands a tick or two later, one more on the worker thread), so the toggle neither blinks
## off nor sends the same state twice (P299, lens 2). The tap's state is dropped once a snapshot
## two ticks on shows it, `HOLD_PENDING_TICKS` after the tap, or for another selection.
func _hold_lit(snap: MatchSnapshot, ids: PackedInt32Array) -> bool:
	var holds: bool = OrderRules.holds(snap, ids, _local())
	if _hold_pending >= 0:
		var stale: bool = snap.tick > _hold_tick + HOLD_PENDING_TICKS or ids != _hold_ids
		# Only a snapshot that can hold the STANCE (stamped a tick on, published a tick later)
		# lets go when it agrees: an older one may agree by chance and the STANCE still land.
		var landed: bool = snap.tick >= _hold_tick + 2 and holds == (_hold_pending == 1)
		if stale or landed:
			_hold_pending = -1
		else:
			return _hold_pending == 1
	return holds


## The order whose aim the running mode is (Board, Unload, Mine or Deploy), which never waits; a
## placement or a strike aim has none on the bar.
func _mode_order() -> StringName:
	if carry_aim != null and carry_aim.is_active():
		match carry_aim.mode:
			CarryAim.Mode.BOARD:
				return &"board"
			CarryAim.Mode.UNLOAD:
				return &"unload"
			CarryAim.Mode.MINE:
				return &"mine"
	if placement != null and placement.active and placement.deploy.id != 0:
		return &"deploy"
	return &""


## Whether Board or Unload shows for the selection `ids` (a carrier order needs an aim to run), and
## its state: lit while its aim is open. Board shows for squads while the player has a carrier that
## takes them, Unload for a loaded carrier; a lit one shows as long as its aim runs.
func _carry_order(id: StringName, snap: MatchSnapshot, ids: PackedInt32Array) -> bool:
	if carry_aim == null or snap == null:
		return false
	var mode: CarryAim.Mode = CarryAim.Mode.BOARD if id == &"board" else CarryAim.Mode.UNLOAD
	var on: bool = carry_aim.mode == mode
	var player: int = _local()
	var shown: bool = on
	if not shown and mode == CarryAim.Mode.BOARD:
		shown = (
			not CarryRules.squads_in(snap, ids, player).is_empty()
			and CarryRules.has_carrier(snap, player)
		)
	elif not shown:
		shown = not CarryRules.loaded_in(snap, ids, player).is_empty()
	_sync_toggle(_buttons[id], on, true)
	return shown


## Whether Mine shows (a minelayer is selected, or its aim runs) and its state: lit while the aim
## runs, dim at the cap (Michael, 2026-11-17), the word "n/cap" (written when it changes).
func _mine_order(snap: MatchSnapshot, ids: PackedInt32Array) -> bool:
	if carry_aim == null or snap == null:
		return false
	var player: int = _local()
	var on: bool = carry_aim.mode == CarryAim.Mode.MINE
	if not on and CarryRules.layers_in(snap, ids, player).is_empty():
		return false
	var laid: int = snap.own_mine_count(player)
	_sync_toggle(_buttons[&"mine"], on, on or laid < snap.mine_cap)
	var shown: Vector2i = Vector2i(laid, snap.mine_cap)
	if shown != _mine_shown:  # The word is written when the count or the cap changes.
		_mine_shown = shown
		(_buttons[&"mine"].get_node("Face/Word") as Label).text = "%d/%d" % [laid, snap.mine_cap]
	return true


## A refused tap of the open aim: that order's button face shakes sideways (the plate stays).
func _shake_order() -> void:
	shakes += 1
	var id: StringName = &"board"
	if carry_aim.mode == CarryAim.Mode.UNLOAD:
		id = &"unload"
	elif carry_aim.mode == CarryAim.Mode.MINE:
		id = &"mine"
	var face: Control = _buttons[id].get_node("Face")
	var reach: float = UiScale.dp(SHAKE_DP)
	var tween: Tween = create_tween()
	for offset: float in [reach, -reach, 0.0]:
		tween.tween_property(face, "position:x", offset, SHAKE_S)


## Deploy is lit (pressed, the green plate) while placement runs its deploy mode.
func _sync_deploy() -> void:
	var on: bool = placement != null and placement.active and placement.deploy.id != 0
	_sync_toggle(_buttons[&"deploy"], on, true)


## An aim opened or closed, or a ring or point moved: the lit buttons and the frozen slot follow.
func _on_carry_changed() -> void:
	_fill(controller.selection.selected)
	_update_slot()


## Whether building order `id` shows for the building in `row`, and its button's state.
func _building_order(id: StringName, snap: MatchSnapshot, row: int) -> bool:
	match id:
		&"mend":
			var on: bool = BuildingOrders.mending(snap, row)
			_sync_toggle(_buttons[id], on, on or BuildingOrders.can_mend(snap, row))
			return true
		&"sell":
			if not BuildingOrders.can_sell(snap, row):
				return false
			_sync_sell(snap, row)
			return true
	return false


## Whether a frame has work: the armed Sell's window runs out.
func _needs_process() -> bool:
	return _arm.is_armed()


## A toggle order: lit (pressed, the green plate) when `on`, dimmed and not tappable when not
## `enabled`; the word and glyph take the theme's colour for the state.
func _sync_toggle(button: Button, on: bool, enabled: bool) -> void:
	button.set_pressed_no_signal(on)
	button.disabled = not enabled
	var plate: StringName = LIT_PLATE if on else PLATE
	if button.theme_type_variation != plate:
		button.theme_type_variation = plate
	_paint(button, LIT_CAPTION if on else (CAPTION if enabled else DIM_CAPTION))


## Sell shows "SELL", or while armed for this building amber "+N", the refund now (formatted when
## it changes). Its width is worked out once per match, for the widest "+N".
func _sync_sell(snap: MatchSnapshot, row: int) -> void:
	var sell: Button = _buttons[&"sell"]
	var armed: bool = _arm.target == snap.unit_id[row]
	if not armed:
		_arm.disarm()
	var word: Label = sell.get_node("Face/Word")
	var refund: int = BuildingOrders.refund(snap, row) if armed else -1
	if refund != _refund_shown:
		_refund_shown = refund
		word.text = "+%d" % refund if armed else "SELL"
	_paint(sell, WARN_CAPTION if armed else CAPTION)
	if snap.match_serial != _widest_serial:
		_widest_serial = snap.match_serial
		var digits: int = str(BuildingOrders.widest_refund(snap)).length()
		_wide[&"sell"] = [WARN_CAPTION, "+" + "8".repeat(digits)]  # 8 is the widest digit.
		_fix_width(&"sell")


## Gives the button's word the caption variation `variation` and its glyph the word's colour, so
## the look comes from the theme alone.
func _paint(button: Button, variation: StringName) -> void:
	var word: Label = button.get_node("Face/Word")
	if word.theme_type_variation != variation:
		word.theme_type_variation = variation
	(button.get_node("Face/Glyph") as TextureRect).modulate = word.get_theme_color(&"font_color")


## The button is as wide as its widest word needs (`_wide`: the caption it is set in and the word),
## never under the order least, so a changing word never shifts it or its neighbours.
func _fix_width(id: StringName) -> void:
	var button: Button = _buttons[id]
	var width: float = UiScale.dp(ORDER_DP.x)
	var wide: Array = _wide.get(id, [])
	if not wide.is_empty():
		var word: Label = button.get_node("Face/Word")
		var font: Font = word.get_theme_font(&"font", wide[0])
		var px: int = word.get_theme_font_size(&"font_size", wide[0])
		var text_px: float = font.get_string_size(wide[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		width = maxf(width, ceilf(text_px) + 2.0 * UiScale.dp(SELL_PAD_DP))
	button.custom_minimum_size.x = width


## Shows the chips that fit in the bar's room (while placement or the strike aim run: in the width
## the bar had as the mode began), one per type while they do, then a "+N" chip for the types left
## out (the old `SelectionPanel`'s rule: "+N" replaces the last chip that does not fit, and where
## not even one chip and "+N" fit, "+N" counts all the types). Deselect and the orders come first,
## so Stop never scrolls out; the chips take what is left. One type always shows its chip. The room
## is what the bar may be at the most (`HudCorners.place` with a content that asks for more than any
## screen has), less Deselect, the orders and the gaps, so the fit never depends on the width it
## gave.
func _fit_chips() -> void:
	_plan_orders()
	var shown: int = _types
	if _types > 0:
		var gap: float = roundf(UiScale.dp(HudCorners.GAP_DP))
		var room: float = _room()  # The bar never grows under the thumb.
		room -= _keys.get_combined_minimum_size().x + _orders.get_combined_minimum_size().x
		# Even the first chip may give way, so "+N" alone counts the types, and the orders never
		# run under BUILD; a single type shows its chip as long as the orders in two rows leave room.
		for count: int in range(_types, -1, -1):
			shown = count
			var need: float = gap * (count + 1)  # Between Deselect, the chips, "+N" and the orders.
			for index: int in count:
				need += _chips[index].get_combined_minimum_size().x
			if count < _types:
				_more.text = "+%d" % (_types - count)
				need += gap + _more_chip.get_combined_minimum_size().x
			if need <= room:
				break
			if count == 0:
				shown = -1  # Not even "+N" fits beside the orders: nothing but the keys and orders.
	for index: int in _chips.size():
		_chips[index].visible = index < shown
	_more_chip.visible = 0 <= shown and shown < _types
	if _more_chip.visible:
		_more.text = "+%d" % (_types - shown)


## The most the bar may take now: what `HudCorners.place` leaves it beside BUILD (the strike button
## and its aim row, the Ready chip), and while a mode runs no more than the width it held.
func _room() -> float:
	var rects: Dictionary[StringName, Rect2] = _rects(true)
	var room: float = rects[HudCorners.BAR].size.x if rects.has(HudCorners.BAR) else INF
	return minf(room, _held_px) if _frozen else room


## Sets how wide the orders may be: their own width in one row while that and the first chip fit
## beside the keys in the bar's room (what `HudCorners.place` leaves beside BUILD, and the width
## held while a mode runs), else what is left, so they wrap into a second row and never run
## under BUILD.
## The width of one button is the least; the chips and "+N" take what the orders leave.
func _plan_orders() -> void:
	var gap: float = roundf(UiScale.dp(HudCorners.GAP_DP))
	var left: float = _room() - _keys.get_combined_minimum_size().x - gap
	var natural: float = _orders.natural_width()
	var with_chip: float = left
	if _types > 0:
		with_chip -= _chips[0].get_combined_minimum_size().x + gap
	var rows: float = _orders.width_for_rows(ORDER_ROWS)
	if _frozen:  # A mode holds the rows it began with (P299, lens 2): never more under the aim.
		rows = _orders.width_for_rows(_held_rows)
	elif rows > left:  # Two rows would run under BUILD: a third, never more (P299).
		rows = _orders.width_for_rows(ORDER_ROWS_MAX)
	var wrap: float = natural
	if natural > with_chip:  # Wrap to what is left, but never into more rows than the bar holds.
		wrap = with_chip if rows <= with_chip else clampf(left, rows, natural)  # Else no chip.
	_orders.wrap_width = maxf(wrap, UiScale.dp(ORDER_DP.x))


## Whether the unit chips take their compact form: the safe width is under `COMPACT_BELOW_DP`.
func _compact() -> bool:
	var margin_dp: float = (
		SafeAreaMargin.DEFAULT_MARGIN_DP if safe_area == null else safe_area.margin_dp
	)
	var safe: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), margin_dp)
	return safe.size.x / UiScale.base_px_per_dp() < COMPACT_BELOW_DP


## Every chip's label asks for its own text again (the text or the dp changed).
func _fit_label() -> void:
	for chip: SelectionChip in _chips:
		chip.fit_label()


## The slot follows the selection, or what it was when a mode began (the freeze).
func _update_slot() -> void:
	var moded: bool = (
		(placement != null and placement.active)
		or (strike_aim != null and strike_aim.active)
		or (carry_aim != null and carry_aim.is_active())
	)
	if moded and not _frozen:
		_held = _slot  # The slot the bar has as the mode begins, not what the selection says now.
		_held_tall = _tall
		_held_rows = _bar_rows
		_held_px = minf(size.x, _room())  # And its width (no more than the aim leaves it).
	var changed: bool = moded != _frozen
	_frozen = moded
	_slot = _held if _frozen else _has
	if changed and not _frozen and controller != null:
		_fill(controller.selection.selected)  # An order that waited out the mode shows again.
	if changed and _frozen:
		_wait_in_mode()  # At the freeze already, not at the next tick (P299, lens 2).
	if changed:
		_fit_chips()  # The room is the held width while the mode runs, the bar's own after it.
	_publish()


func _queue_publish() -> void:
	if not _publish_queued:
		_publish_queued = true
		_publish.call_deferred()


## Tells the state the slot and the content width (dp); it tells the parts that stand by the bar.
func _publish() -> void:
	_publish_queued = false
	_published = _content_dp()
	_published_tall = _tall
	_published_rows = _bar_rows
	feed.state.set_bar(_slot, _published, _tall, _bar_rows)
	place()


## The width the content asks for, in dp: the row, and the orders the scroll does not count.
func _content_dp() -> float:
	var asks: float = _row.get_combined_minimum_size().x
	return ceilf(asks) / UiScale.base_px_per_dp()  # Whole px, so the row never asks for more.


func _on_state_changed(_previous: HudState.Unfold) -> void:
	place()


## The layout's rects: with the width the content asks for now, or (`widest`) with a content that
## asks for more than any screen has, which gives the room the bar may take at the most.
func _rects(widest: bool) -> Dictionary[StringName, Rect2]:
	var dp: float = UiScale.base_px_per_dp()
	var shown: HudCorners.Shown = HudCorners.Shown.new()
	feed.state.fill(shown)
	feed.state.fill_bar(shown)
	shown.bar_tall = _tall
	shown.bar_rows = _bar_rows
	shown.bar = true  # Its own rect is asked for whether it holds the slot or not.
	if widest:
		shown.bar_width = INF
	shown.ready = build_button != null and build_button.ready_type >= 0
	if strike_aim != null:  # The strike button and its aim row stand beside the taller bar.
		shown.strike = strike_aim.owned
		shown.aim = strike_aim.active
	var margin_dp: float = (
		SafeAreaMargin.DEFAULT_MARGIN_DP if safe_area == null else safe_area.margin_dp
	)
	var safe: Rect2 = SafeAreaMargin.rect_inside(get_viewport().get_visible_rect(), margin_dp)
	return HudCorners.place(safe, HudLayout.is_portrait(), dp, mirror, shown)


## Takes the rect `HudCorners.place` gives the bar; hidden without a slot, under the upright sheet
## and in the pause menu.
func place() -> void:
	if _types > 0:
		_fit_chips()  # The room changes with the Ready chip, the drawer and the window.
	else:
		_plan_orders()
	# Tall while Stop shows or the orders wrap (wrapping follows the width, never the height); a
	# mode holds the height it began with.
	_tall = _held_tall if _frozen else (_buttons[&"stop"].visible or _orders.rows() > 1)
	_bar_rows = _held_rows if _frozen else maxi(_orders.rows(), ORDER_ROWS)
	var rects: Dictionary[StringName, Rect2] = _rects(false)
	_row.layout_direction = (
		Control.LAYOUT_DIRECTION_RTL if mirror else Control.LAYOUT_DIRECTION_LTR
	)
	visible = _slot and rects.has(HudCorners.BAR) and not feed.state.is_open(HudState.Unfold.PAUSE)
	if rects.has(HudCorners.BAR):
		position = rects[HudCorners.BAR].position
		size = rects[HudCorners.BAR].size
		_row.size = size  # The row is the bar's size now; a row that grew once must not stay grown.
		_row.position.y = minf(0.0, size.y - _row.get_combined_minimum_size().y)  # Grows upward.
	# The sizes settled after the last tell.
	if (
		_tall != _published_tall
		or _bar_rows != _published_rows
		or not is_equal_approx(_content_dp(), _published)
	):
		_queue_publish()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		DetachedParts.free_unparented([_clear, _more, _more_chip, _keys, _orders, _row])
		return
