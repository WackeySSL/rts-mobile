class_name BuildSidebar
extends Control
## The build drawer (ADR 0025 sections 5 and 6, plan P120; it grew out of ADR 0019 section 1, ADR
## 0023 section 12 and ADR 0024): a side panel at the right edge in landscape, a bottom sheet in
## portrait, over the map. From the top: the handle row (upright; one full-width 48 dp close button
## with the chevron in its middle, pointing down; Michael, 2026-12-15, row 214), the tabs, three to
## five (an icon over the name), and the grid of the open tab's item cards, which scrolls
## vertically. Sideways the close chevron is a 48 dp handle on the panel's left (map-side) edge,
## outside the tabs row (Michael, 2026-11-15, ADR 0025 section 5).
## The economy pill stays in its corner while the drawer is open (Michael, 2026-11-05; ADR 0025's
## "folds under the drawer" no longer holds). It sends nothing to the sim but Commands through
## `PlayerController.command_sink`: a tap on an available card is one QUEUE, a hold on any card
## cancels the last of its type queued (Michael, 2026-11-05). It reads the published snapshot only
## and never keeps one.
## Open or closed is `HudState`'s DRAWER (`feed.state`, ADR 0025 section 1), view state only: no
## Command, nothing in the sim. A match starts closed. A gesture on the map, the start of placement
## or of a strike aim, another unfold and the close button fold it (the feed and the state do the
## folding; a swipe past `drawer_swipe_dp` toward the edge it came from does too: landscape any
## horizontal drag on the panel, portrait a drag that starts on the handle or the tabs). BUILD and
## the Ready chip open it; selecting an own producer never does (Michael, 2026-11-18, P310: mending
## a building in combat must not open it): it only sets the tab, so BUILD opens there
## (`set_selected`); the end of a placement (a build, the X, the match's end) does
## not open it: the drawer stays down (Michael, 2026-11-05).
## Starting a placement from the drawer again (a READY card tapped while one runs) closes it, as
## the first start did.
## This node is the clipping holder (a plain `Control` with `clip_contents`), over the part of
## the drawer that has slid in: `Backdrop` is at the drawer's full size (`HudCorners`' DRAWER
## rect, reaching on to the screen's edge, its content inside the safe rect, except that upright the
## card list runs on to the screen's edge and scrolls under the gesture bar, `GridRoom`'s foot
## letting its last row clear it; Michael, 2026-11-05) and the holder's extent
## slides over `menu_slide_ms` (ADR 0024 section 8): its width in landscape, its height in portrait.
## Input never waits: what is outside the holder is neither drawn nor picked. A turn ends a slide at
## its target and lays the drawer out for the other orientation.
## The sheet's height goes to `HudLayout.bottom_zone_dp` and its real top on the screen to
## `HudLayout.menu_top_px` (ADR 0024 section 4), and `zone_changed` tells whoever lifts something by
## them (the strike row). Upright the zone is the sheet's height while the drawer is open and 0
## while it is closed; sideways it is 0.
## Cards: one `ItemTile` per buildable type (icon: its P99b item card), made per match from the
## snapshot's type tables, those of the open tab and of the local player's faction shown. The
## faction is that of the player's own rows (`type_faction`, the producer-faction rule of
## `Production.apply_queue`). A tile is READY (a finished structure at the head of its queue: a tap
## enters placement mode, plan P86; the check mark and the X stand beside the ghost,
## `GhostControls`), LOCKED, FULL at its `owned_max`, UNAFFORDABLE, FULL (a full queue) or
## AVAILABLE, in that order. A tap on one that cannot take an item shakes it. Until P120c the READY
## card is reached through BUILD and the Structures tab.
## The look is the inherited theme's (`HudPlate` for the backdrop, `SidebarTab`, `ItemCaption` and
## the `ItemTile` family), the sizes are dp.

## Emitted when another tab opens, by a tap or by `select_tab`.
signal tab_selected(tab: int)
## The drawer was opened or closed (at the request, not at the end of the slide), or was laid out
## anew by a resize while open.
signal state_changed
## The sheet's top on the screen and the zone's height changed, both base px: a request, a frame of
## the slide, a resize. What rides on the drawer (the strike row) lifts by these.
signal zone_changed(top_px: float, height_px: float)
## A tap on a card that cannot act (`ItemTile.State`, e.g. UNAFFORDABLE): the card shakes and the
## commander may say so (ADR 0057 Amendment 1, `CommanderVoice`).
signal refused(type: int, state: int)

const ICON_ART: String = "res://assets/art/svg/icons/%s.svg"
const THEME_TYPE: StringName = &"HudPlate"  ## The square panel plate of ADR 0049 section 3 (P611).
const FOSSIL_SIDE: StringName = &"fossil"  ## The faction id whose accent is the orange.
const TAB_FOSSIL_VARIATION: StringName = &"SidebarTabFossil"
const TAB_VARIATION: StringName = &"SidebarTab"
## The room a tab's content keeps clear at each side: the 2 dp edge the plate had before the
## Treadline look (P611), when its border was that wide; the look's own tab has no side border.
const TAB_EDGE_DP: float = 2.0
## The tab names by `World.Tab`; the icon of a tab is `tab_<name in lower case>`.
const TAB_NAMES: PackedStringArray = ["Structures", "Infantry", "Vehicles", "Flight", "Research"]
## The first tab that shows only while the faction has items on it (P244: Flight, the airfield's;
## P248: Research, the engineering centre's).
const FIRST_OPTIONAL_TAB: int = World.Tab.FLIGHT
const TAB_DP: float = 56.0  ## An icon over the name needs more than the 48 dp of a bare icon.
const TAB_ICON_DP: float = 22.0
## A tab with no name shown (the crowded row, `_fit_tabs`) is this wide: the touch target's least.
const TAB_BARE_DP: float = 48.0
## The most tabs whose names all fit the narrowest drawer (312 dp: 280 dp of row), at 14 sp with
## "Structures" the widest; beyond it `_fit_tabs` measures.
const NAMED_TABS_MAX: int = 3
const NAME_VARIATION: StringName = &"ItemCaption"  ## 14 sp: "Structures" fits a tab.
const CLOSE_DP: float = HudCorners.CLOSE_DP  ## The close chevron's size, both ways.
## Beside the backdrop's own 8 dp: the 16 dp each side that three 88 dp cards need 312 dp for.
const PAD_DP: float = 8.0
const GAP_DP: float = 8.0
const CARD_SLACK_PX: float = 2.0  ## The cards leave this much of the width over (px rounding).
## Clear space each side of a tab's name inside the plate's borders (P605: Roboto Condensed Bold
## "Structures" filled its tab edge to edge and touched the next tab's selection frame).
const TAB_NAME_PAD_DP: float = 4.0
const TAB_GAP_DP: float = 2.0  ## Between the tabs and the close button: "Structures" needs it.
## The grid's least height: the drawer's content must fit the safe height on `web_phone_small`
## (ADR 0025 section 5: the grid scrolls there), so no whole card row is asked for.
const FIT_LEAST_DP: float = 48.0

## Tests only, like `UiScale`'s override: the slide's duration in ms, or -1 for the settings'. A
## test that sets one clears it in `after_test`, and never writes `menu_slide_ms` into the resource.
static var _slide_override: int = -1

@export var runner: MatchRunner
@export var controller: PlayerController  ## The Commands' sink, the haptic, the selection.
@export var placement: PlacementController  ## A tap on a READY card begins it. None: no placement.
@export var feed: HudStateFeed  ## Its `state` says whether the drawer is open.
@export var safe_area: SafeAreaMargin  ## Its gap is the safe rect's (ADR 0025 section 2).

## The open tab, a `World.Tab`.
var tab: int = World.Tab.STRUCTURES

var _backdrop: PanelContainer = PanelContainer.new()  ## The drawer, at its full size.
## The padding; sideways the screen edge too, upright its foot takes the panel's margin back.
var _pad: MarginContainer = MarginContainer.new()
var _stack: VBoxContainer = VBoxContainer.new()
var _grab: HBoxContainer = HBoxContainer.new()  ## The handle's row, upright only.
var _close: Button = Button.new()
var _chevron: TextureRect = TextureRect.new()  ## Faces the edge the drawer leaves by.
var _tab_row: HBoxContainer = HBoxContainer.new()
var _tabs: Array[Button] = []
var _tab_icons: Array[TextureRect] = []
var _tab_names: Array[Label] = []
var _pull_plate: PanelContainer = PanelContainer.new()  ## Sideways: the close handle's plate.
var _hint: ScrollHint = ScrollHint.new()  ## The card list's scroll pill (row 220).
var _items: ScrollContainer = ScrollContainer.new()
var _items_fit: DpMinSize = DpMinSize.new()  ## The least height of `_items`: a sliver of a row.
var _makers: PackedInt32Array = PackedInt32Array()  ## The type that produces each tab, else -1.
var _grid_room: MarginContainer = MarginContainer.new()  ## Around the grid: the foot room upright.
var _grid: GridContainer = GridContainer.new()
var _tiles: Array[ItemTile] = []
var _fossil: bool = false  ## The local side is the Derrick League (`_faction`'s id).
var _faction: int = -1  ## The local player's faction (`type_faction`); -1 until a row shows it.
var _seen: Vector2i = Vector2i(-1, -1)  ## Serial and tick of the snapshot last read.
var _built: Vector2i = Vector2i(-1, -1)  ## Match serial and type count the tiles are made for.
var _owned: PackedInt32Array = PackedInt32Array()  ## Scratch of a refresh: own rows per type.
## ... and the complete ones (`build_left` 0): a site is no producer and meets no requirement, as
## in the sim (`Production.producer_row`, `Production._owns`; row 207).
var _complete: PackedInt32Array = PackedInt32Array()
var _producers: PackedInt32Array = PackedInt32Array()  ## And own producers per tab.
## Per type, 1 while the mission forbids it to the local player (`mission_allowed` 0, ADR 0056
## section 10; Michael 2026-11-30: option a): its card is hidden, not shown locked.
var _hidden: PackedByteArray = PackedByteArray()
var _cancelling: Command = null  ## The CANCEL of a hold in flight; holds wait for a newer tick.
var _sliding: bool = false
var _extent: float = 0.0  ## How far the drawer has slid in, base px along its axis.
var _target: float = 0.0  ## And where the slide goes: 0 or `_open_px`.
var _from: float = 0.0
var _elapsed: float = 0.0  ## Ms into the slide.
var _duration: float = 0.0  ## Ms the slide takes: the share of `menu_slide_ms` its distance needs.
var _open_px: float = 0.0  ## The open drawer's extent along its axis, base px.
var _rect: Rect2 = Rect2()  ## The drawer's rect from `HudCorners.place`, base px.
var _edge: float = 0.0  ## From the safe rect to the screen's edge the drawer leaves by, base px.
var _dp_px: float = 1.0  ## `UiScale.base_px_per_dp()` and the orientation, read by `_measure`: the
var _portrait: bool = false  ## frames of a slide ask `UiScale` for nothing.
var _placed: bool = false  ## The first layout is in: a later change may slide.
var _told: Vector2 = Vector2(NAN, NAN)  ## The top and the height `zone_changed` last said.
var _swipe: int = -1  ## The index of the finger that may swipe the drawer shut, else -1.
var _swipe_from: Vector2 = Vector2.ZERO
var _default_settings: InputSettings = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # Only the backdrop takes touches.
	clip_contents = true  # What the slide has not uncovered is neither drawn nor picked.
	visible = false
	_backdrop.name = "Backdrop"
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP  # A touch on the drawer never reaches the map.
	_backdrop.theme_type_variation = THEME_TYPE
	add_child(_backdrop)
	_pad.name = "Pad"
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(_pad)
	_stack.name = "Stack"
	_pad.add_child(_stack)
	_build_grab()
	_build_tabs()
	_items.name = "Items"
	_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # A finger drags it.
	_items.add_child(_items_fit)
	_grid_room.name = "GridRoom"
	_grid_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items.add_child(_grid_room)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_room.add_child(_grid)
	_stack.add_child(_items)
	select_tab(tab)
	_hint.scroll = _items  # The card list scrolls with no bar of its own (row 220).
	add_child(_hint)
	_apply_dp()  # Sets the zone before the strike row reads it.
	get_viewport().size_changed.connect(_apply_dp)
	feed.state.changed.connect(_on_hud_changed)
	if controller != null:
		controller.selection_changed.connect(set_selected)


func _exit_tree() -> void:
	HudLayout.bottom_zone_dp = 0.0
	HudLayout.menu_top_px = INF
	HudLayout.drawer_side_dp = 0.0


## Tests only: the slide takes `ms` (0: the state's layout shows at once) whatever the settings say.
static func set_slide_ms_override(ms: int) -> void:
	_slide_override = ms


static func clear_slide_ms_override() -> void:
	_slide_override = -1


func is_open() -> bool:
	return feed.state.is_open(HudState.Unfold.DRAWER)


## Opens the drawer (an unfold: it closes the radar's full map and the economy card).
func open() -> void:
	feed.state.open(HudState.Unfold.DRAWER)


## The Ready chip's tap (ADR 0025 section 4, until P130): opens the drawer on the Structures tab
## with the finished structure's card in view. The grid sorts a moment after the tab changes, so
## the scroll waits a frame.
func show_ready() -> void:
	select_tab(World.Tab.STRUCTURES)
	open()
	await get_tree().process_frame
	for tile: ItemTile in _tiles:
		if tile.tab == World.Tab.STRUCTURES and tile.state == ItemTile.State.READY:
			reveal_tile(tile)
			return


## Scrolls the list so `tile` is in view and clear of the foot room (P120i; the tutorial's ring
## asks for it once per step, ADR 0048 section 5). Upright the scroll area runs on under the
## gesture bar: the card must clear the foot room. A card taller than the room shows its top.
func reveal_tile(tile: ItemTile) -> void:
	var clear: float = _items.size.y - _grid_room.get_theme_constant(&"margin_bottom")
	if tile.size.y > clear:  # A short grid: show the card's top, not its foot.
		_items.scroll_vertical = roundi(tile.position.y)
	else:
		_items.ensure_control_visible(tile)
		_items.scroll_vertical = maxi(
			_items.scroll_vertical, ceili(tile.position.y + tile.size.y - clear)
		)


## Closes the drawer (its close button; a gesture on the map does it through the feed).
func collapse() -> void:
	feed.state.close(HudState.Unfold.DRAWER)


## Moves the slide on by `seconds`: the frame's work, and what a test steps by hand. The extent
## eases out (cubic); the end is the target exactly.
func advance(seconds: float) -> void:
	if not _sliding:
		return
	_elapsed += seconds * 1000.0
	var share: float = clampf(_elapsed / _duration, 0.0, 1.0)
	_sliding = share < 1.0
	_apply_extent(lerpf(_from, _target, 1.0 - pow(1.0 - share, 3.0)))


## The unfold changed: slide to the new state.
func _on_hud_changed(previous: HudState.Unfold) -> void:
	_swipe = -1  # A finger still down on a folded drawer swipes nothing.
	var folded: bool = previous == HudState.Unfold.DRAWER and not is_open()
	if folded or is_open():
		_place(false)
		state_changed.emit()


## A frame moves the slide on, and reads the published snapshot when it is a new one (a tick, or a
## new match): a frame has at most one publish to see, and the numbers change only a few times a
## second.
func _process(delta: float) -> void:
	advance(delta)
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap != null and Vector2i(snap.match_serial, snap.tick) != _seen:
		refresh()


## A drag toward the edge the drawer came from, past `drawer_swipe_dp`, closes it (ADR 0025 section
## 5). Seen before the GUI and consumed by no one: the cards and the tabs still get their touches.
## Landscape: any horizontal drag that starts on the panel; upright only one that starts on the
## handle or the tabs (the grid's own scroll is vertical).
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if touch != null:
		var on: bool = touch.pressed and _swipe_zone(touch.position)
		if on and _swipe < 0:
			_swipe = touch.index
			_swipe_from = touch.position
		elif touch.index == _swipe:
			_swipe = -1
	elif drag != null and drag.index == _swipe:
		var moved: Vector2 = drag.position - _swipe_from
		var toward: float = moved.y if _portrait else moved.x
		var across: float = moved.x if _portrait else moved.y
		if toward >= UiScale.dp(_input_settings().drawer_swipe_dp) and toward > absf(across):
			_swipe = -1
			collapse()


## Whether a touch at `at` starts a swipe: sideways the panel, upright the handle and the tabs.
func _swipe_zone(at: Vector2) -> bool:
	if not _portrait:
		return _backdrop.get_global_rect().has_point(at)
	return _grab.get_global_rect().has_point(at) or _tab_row.get_global_rect().has_point(at)


## Reads the published snapshot: the cards' states from the local player's queues and rows.
func refresh() -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null or runner.scenario == null:
		return
	var player: int = runner.scenario.local_player
	_seen = Vector2i(snap.match_serial, snap.tick)
	_refresh_items(snap, player)


## Opens tab `index` (a `World.Tab`; another value is ignored).
func select_tab(index: int) -> void:
	if index < 0 or index >= _tabs.size():
		return
	for at: int in _tabs.size():
		_tabs[at].set_pressed_no_signal(at == index)  # A tap on the open tab keeps it open.
		_tab_icons[at].modulate = _tab_tint(at == index)
	if index != tab:
		tab = index
		_items.scroll_vertical = 0
		_show_tab()
		tab_selected.emit(index)


## The selection hook (ADR 0019 section 1, ADR 0024 section 6): a lone own building that produces a
## tab sets that tab and never opens or closes the drawer (P310): a tap on the map folds it as every
## map gesture does, and BUILD then opens on the building's tab. The building selection (plan P84d)
## needs only to put the building's id in the selection; units and anything else leave the tab and
## the state as they are.
func set_selected(ids: PackedInt32Array) -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null or ids.size() != 1:
		return
	if controller != null and controller.handing_over and is_open():
		return  # A deploy's handover keeps an open drawer's tab under the thumb (P862).
	var row: int = snap.index_of(ids[0])
	if row >= 0 and snap.owner[row] == _local_player():
		var produces: int = snap.type_produces[snap.type_index[row]]
		if produces >= 0 and produces < _tabs.size():
			select_tab(produces)


static func _entry(values: PackedInt32Array, player: int) -> int:
	return values[player] if player >= 0 and player < values.size() else 0


## The slots of a queue. The snapshot has no `queue_slots` yet (a P81 follow-up: one line in
## `COPIED_SCALARS`), but `queue_type` holds them per player and tab, `credits` has one entry per
## player, so the quotient is the slots; 0 for a snapshot with no players.
@warning_ignore("integer_division")
static func _queue_slots(snap: MatchSnapshot) -> int:
	var queues: int = snap.credits.size() * World.TABS
	return snap.queue_type.size() / queues if queues > 0 else 0


func _local_player() -> int:
	return -1 if runner == null or runner.scenario == null else runner.scenario.local_player


static func _min_dp(control: Control, size_dp: Vector2) -> void:
	var min_size: DpMinSize = DpMinSize.new()
	min_size.min_dp = size_dp
	control.add_child(min_size)


## The handle's row (upright only): it holds the close button, as wide as the row (`_seat_close`).
func _build_grab() -> void:
	_grab.name = "Grab"
	_grab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(_grab)


## The close chevron, toward the edge the drawer leaves by: upright the whole handle row (a tap
## anywhere on it closes; row 214), sideways a handle on the panel's map-side edge (`_seat_close`),
## never in the tabs row.
func _build_close() -> void:
	_close.name = "Close"
	_close.flat = true
	_pull_plate.name = "PullPlate"
	_pull_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pull_plate.theme_type_variation = THEME_TYPE
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(collapse)
	_min_dp(_close, Vector2(CLOSE_DP, CLOSE_DP))
	_chevron.texture = load(ICON_ART % "glyph_chevron")
	_chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chevron.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chevron.resized.connect(func() -> void: _chevron.pivot_offset = _chevron.size / 2.0)
	_close.add_child(_chevron)


## The side's accent for the open tab's bar and the tiles' lit line and Ready banner: theme types
## (`SidebarTabFossil`, `ItemTileLitFossil`, `ItemBannerFossil`), no overrides.
func _set_side(snap: MatchSnapshot) -> void:
	var fossil: bool = (
		_faction >= 0
		and _faction < snap.faction_ids.size()
		and snap.faction_ids[_faction] == FOSSIL_SIDE
	)
	if fossil == _fossil:
		return
	_fossil = fossil
	for button: Button in _tabs:
		button.theme_type_variation = TAB_FOSSIL_VARIATION if fossil else TAB_VARIATION
	for tile: ItemTile in _tiles:
		tile.set_side(fossil)


## The tabs: an icon over the name each (`tab_<name>`, grey at rest and white when open, from the
## theme's `SidebarTab` colours). The open tab is the lighter plate with the thick bar at its foot.
## The icon and the name are the tab's own children, so the name takes the 14 sp of `ItemCaption`
## and the tab stays `TAB_DP` high (a Button's own icon over text measured 84 dp).
func _build_tabs() -> void:
	_tab_row.name = "Tabs"
	_stack.add_child(_tab_row)
	for index: int in TAB_NAMES.size():
		var button: Button = Button.new()
		button.name = "Tab%s" % TAB_NAMES[index]
		button.theme_type_variation = TAB_VARIATION
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE  # No focus ring left behind after a tap.
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(select_tab.bind(index))
		_min_dp(button, Vector2(TAB_DP, TAB_DP))
		var content: VBoxContainer = VBoxContainer.new()
		content.name = "Content"
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 0)
		content.set_anchors_preset(Control.PRESET_FULL_RECT)
		button.add_child(content)
		var icon: TextureRect = TextureRect.new()
		icon.name = "Icon"
		icon.texture = load(ICON_ART % ("tab_" + TAB_NAMES[index].to_lower()))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_min_dp(icon, Vector2(TAB_ICON_DP, TAB_ICON_DP))
		content.add_child(icon)
		var label: Label = Label.new()
		label.name = "Name"
		label.text = TAB_NAMES[index]
		label.theme_type_variation = NAME_VARIATION
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
		_tab_names.append(label)
		_tab_row.add_child(button)
		_tabs.append(button)
		_tab_icons.append(icon)
	_build_close()


## The icon's tint: the open tab's white or the resting grey, from the tab's theme colours.
func _tab_tint(open: bool) -> Color:
	return get_theme_color(&"icon_pressed_color" if open else &"icon_normal_color", TAB_VARIATION)


## Makes the tiles again when the match or the type tables changed, then shows each one's state.
func _refresh_items(snap: MatchSnapshot, player: int) -> void:
	var key: Vector2i = Vector2i(snap.match_serial, snap.type_tab.size())
	if key != _built:
		_built = key
		_cancelling = null  # A new match: the old Command and ticks mean nothing.
		_build_tiles(snap)
	if _tiles.is_empty():
		return
	_owned.resize(snap.type_tab.size())
	_owned.fill(0)
	_complete.resize(snap.type_tab.size())
	_complete.fill(0)
	var faction: int = -1
	for row: int in snap.unit_id.size():
		if snap.owner[row] == player:
			_owned[snap.type_index[row]] += 1
			if snap.build_left[row] == 0:
				_complete[snap.type_index[row]] += 1
			if faction < 0:
				faction = snap.type_faction[snap.type_index[row]]
	if faction >= 0 and faction != _faction:  # Kept when the last row of it is gone.
		_faction = faction
		_set_side(snap)
		_show_tab()
	_producers.resize(World.TABS)
	_producers.fill(0)
	for type: int in _complete.size():
		if _complete[type] > 0 and snap.type_produces[type] >= 0:
			_producers[snap.type_produces[type]] += 1
	_makers.resize(World.TABS)
	_makers.fill(-1)
	for type: int in snap.type_produces.size():
		var made: int = snap.type_produces[type]
		var kin: bool = snap.type_faction[type] < 0 or snap.type_faction[type] == _faction
		if made >= 0 and made < World.TABS and kin and (_makers[made] < 0 or _owned[type] > 0):
			_makers[made] = type
	if _hide_forbidden(snap, player):
		_show_tab()
	var slots: int = _queue_slots(snap)
	for tile: ItemTile in _tiles:
		_show_tile(tile, snap, player, slots)


## One tile's state, queued count and progress from the player's queue of its tab.
func _show_tile(tile: ItemTile, snap: MatchSnapshot, player: int, slots: int) -> void:
	var type: int = tile.type_index
	var queue: int = player * World.TABS + tile.tab
	var count: int = _entry(snap.queue_count, queue)
	var queued: int = 0
	for slot: int in count:
		queued += 1 if snap.queue_type[queue * slots + slot] == type else 0
	var head: bool = count > 0 and snap.queue_type[queue * slots] == type
	var goal: int = maxi(snap.type_build_ticks[type], 1) * Production.PROGRESS_PER_TICK
	var done: float = 0.0
	if head:
		done = clampf(float(_entry(snap.queue_progress, queue)) / goal, 0.0, 1.0)
	var requires: int = snap.type_requires[type]
	var state: ItemTile.State = ItemTile.State.AVAILABLE
	if head and done >= 1.0 and tile.tab == World.Tab.STRUCTURES:
		state = ItemTile.State.READY
	elif _researched(snap, player, type):
		state = ItemTile.State.RESEARCHED
	elif _producers[tile.tab] == 0 or (requires >= 0 and _complete[requires] == 0):
		state = ItemTile.State.LOCKED
	elif _at_owned_max(snap, player, type, slots):
		state = ItemTile.State.FULL  # One you may not own more of: FULL whatever the bank holds.
	elif _entry(snap.credits, player) < price_of(snap, player, type):
		state = ItemTile.State.UNAFFORDABLE
	elif count >= slots:
		state = ItemTile.State.FULL
	tile.set_price(price_of(snap, player, type))
	tile.show_state(state, queued, done)
	var lacks: int = -1
	if state == ItemTile.State.LOCKED:
		lacks = _makers[tile.tab] if _producers[tile.tab] == 0 else requires
	tile.set_needs(snap.type_names[lacks] if lacks >= 0 else "")


## What `type` costs `player` now: its cost, or the credits while the refinery rescue is open for
## the player and the type is a refinery (plan row 238; the sim's `Rescue.price`).
static func price_of(snap: MatchSnapshot, player: int, type: int) -> int:
	var cost: int = snap.type_cost[type]
	if player == 0 or snap.rescue_open != player:
		return cost
	var refinery: bool = snap.type_dock_x[type] != 0 or snap.type_dock_y[type] != 0
	return clampi(_entry(snap.credits, player), 0, cost) if refinery else cost


## Whether `player` is at `type_owned_max` of `type` by the sim's own rule (`Deploy.at_owned_max`,
## ADR 0063 section 1): the card shows FULL and a tap shakes it, as the sim would drop the QUEUE.
func _at_owned_max(snap: MatchSnapshot, player: int, type: int, slots: int) -> bool:
	return Deploy.at_owned_max(
		snap.type_owned_max,
		snap.owner,
		snap.type_index,
		snap.hp,
		snap.queue_type,
		snap.queue_count,
		slots,
		player,
		type
	)


## Writes `_hidden` from the snapshot; true when it changed (the open tab is laid out again, so the
## grid closes up with no gap; a tab left empty shows its usual empty grid and stays).
func _hide_forbidden(snap: MatchSnapshot, player: int) -> bool:
	var changed: bool = _hidden.size() != snap.type_tab.size()
	_hidden.resize(snap.type_tab.size())
	for type: int in _hidden.size():
		var hide: int = int(_forbidden(snap, player, type))
		changed = changed or _hidden[type] != hide
		_hidden[type] = hide
	return changed


## Whether the mission forbids `player` the type. Without a mission every entry is 1; an entry past
## the array is allowed.
static func _forbidden(snap: MatchSnapshot, player: int, type: int) -> bool:
	var entry: int = player * snap.type_tab.size() + type
	return entry >= 0 and entry < snap.mission_allowed.size() and snap.mission_allowed[entry] == 0


## Whether `player` has researched the upgrade that the research item `type` gives (P248).
static func _researched(snap: MatchSnapshot, player: int, type: int) -> bool:
	var up: int = snap.type_upgrade[type] if type < snap.type_upgrade.size() else -1
	return up >= 0 and (_entry(snap.upgrades, player) >> up) & 1 == 1


## One tile per buildable type, in the type table's order, for the snapshot's match.
func _build_tiles(snap: MatchSnapshot) -> void:
	for old: ItemTile in _tiles:
		_grid.remove_child(old)
		old.queue_free()
	_tiles.clear()
	_faction = -1  # The match's own rows tell it again (`_refresh_items`).
	_fossil = false
	for button: Button in _tabs:
		button.theme_type_variation = TAB_VARIATION
	_hidden.clear()  # And the mission's closed types.
	var settings: InputSettings = _input_settings()
	for type: int in snap.type_tab.size():
		var type_tab: int = snap.type_tab[type]
		if type_tab < 0 or type_tab >= World.TABS:
			continue
		var tile: ItemTile = ItemTile.new()
		tile.name = "Tile_%s" % snap.type_ids[type]
		tile.setup(
			type,
			type_tab,
			CardArt.of(snap.type_ids[type]),  # The generated or pre-rendered card.
			snap.type_cost[type],
			snap.type_names[type]
		)
		tile.faction = snap.type_faction[type]
		tile.fossil = _fossil
		tile.hold_ms = settings.long_press_ms
		tile.slop_dp = settings.tap_slop_dp
		tile.chose.connect(_on_chose.bind(tile))
		tile.long_pressed.connect(_on_long_pressed.bind(tile))
		tile.dragged.connect(_scroll_by)
		_grid.add_child(tile)
		_tiles.append(tile)
	_show_tab()


## Shows the tiles of the open tab that the local player's faction may queue and the mission does
## not forbid, as cards of the orientation's size, in as many columns as the drawer's width holds.
func _show_tab() -> void:
	var card: Vector2 = ItemTile.CARD_PORTRAIT_DP if _portrait else ItemTile.CARD_DP
	# As many columns as the width holds, on every tab, and the cards are as wide as the columns
	# share the room (whole px, `CARD_SLACK_PX` short in all, so the rounding stays inside the
	# drawer). A row of as many cards as columns expands over the slack and ends at the right edge,
	# with the margin the left edge has. A shorter row must not expand: the grid counts the empty
	# columns as expanding and would spread their gaps over its cards, so its cards keep the width.
	var room: float = _rect.size.x / _dp_px - 4.0 * PAD_DP + GAP_DP
	var columns: int = maxi(floori(room / (card.x + GAP_DP)), 1)
	var width_px: float = floorf((room - GAP_DP) * _dp_px) - CARD_SLACK_PX
	var gap_px: float = roundf(GAP_DP * _dp_px)
	card.x = maxf(card.x, floorf((width_px - (columns - 1) * gap_px) / columns) / _dp_px)
	var lines: int = ItemTile.RESEARCH_LINES if tab == World.Tab.RESEARCH else 1
	if not _portrait:
		card.y = _side_card_high(card.y, lines)
	var shown: int = 0
	# The rule for the optional tabs (Flight and Research): a tab shows while the local faction's
	# list holds an item on it (`kin`: no faction or ours), or while it is the open tab, so a
	# selected airfield always opens its tab. Cards are locked until the producer stands, as the
	# Vehicles tab's are. A faction with no aircraft in its list sees three tabs.
	for index: int in range(FIRST_OPTIONAL_TAB, _tabs.size()):
		_tabs[index].visible = index == tab
	for tile: ItemTile in _tiles:
		var kin: bool = tile.faction < 0 or tile.faction == _faction
		var hidden: bool = tile.type_index < _hidden.size() and _hidden[tile.type_index] == 1
		tile.visible = tile.tab == tab and kin and not hidden
		shown += 1 if tile.visible else 0
		if kin and tile.tab >= FIRST_OPTIONAL_TAB and tile.tab < _tabs.size():
			_tabs[tile.tab].visible = true
	_fit_tabs()
	var fill: int = Control.SIZE_EXPAND_FILL if shown >= columns else Control.SIZE_FILL
	for tile: ItemTile in _tiles:
		tile.set_card(card, lines)
		tile.size_flags_horizontal = fill
	_items_fit.min_dp = Vector2(0.0, FIT_LEAST_DP)
	_grid.columns = columns


## Sideways the panel is the full safe height, so its card list's height is fixed: the open tab's
## cards grow, never shrink, just enough that the list ends on a whole row (row 219, as the upright
## sheet does, ADR 0025 section 5), so no card stands cut at the panel's foot, name out of sight.
func _side_card_high(card_dp: float, lines: int) -> float:
	var extra: float = ItemTile.CAPTION_LINE_DP * (lines - 1)
	var gap: float = roundf(GAP_DP * _dp_px)
	var panel: StyleBox = _backdrop.get_theme_stylebox(&"panel")
	var list: float = _rect.size.y - panel.get_margin(SIDE_TOP) - panel.get_margin(SIDE_BOTTOM)
	list -= roundf(PAD_DP * _dp_px)  # The pad's foot (`_apply_dp`).
	for child: Node in _stack.get_children():
		if child == _items:
			break
		if (child as Control).visible:
			list -= (child as Control).get_combined_minimum_size().y + gap
	var rows: int = maxi(floori((list + gap) / (ceilf((card_dp + extra) * _dp_px) + gap)), 1)
	return maxf(card_dp, floorf((list + gap) / rows - gap) / _dp_px - extra)


## The Flight and Research tabs show only while the faction has items on them, so the tab
## row holds three tabs, then four (P244), then five (P248). Every tab shows its name while the
## names fit the row
## (measured: each tab as wide as its name inside the plate's borders and the gaps, against
## `_row_room`). When they do not (more than `NAMED_TABS_MAX` tabs on a
## narrow drawer: "Structures" spilled into its neighbour on a 6-inch phone) only the open tab
## keeps its name and the others are bare icons of `TAB_BARE_DP`, so every tab stays a 48 dp target.
func _fit_tabs() -> void:
	var shown: int = 0
	var names_px: float = 0.0
	var open_px: float = 0.0  # The open tab named, every other one bare.
	var edges: float = 0.0
	var bare_px: float = TAB_BARE_DP * _dp_px
	var pad_px: float = TAB_NAME_PAD_DP * _dp_px
	for index: int in _tabs.size():
		if not _tabs[index].visible:
			continue
		shown += 1
		edges = 2.0 * roundi(UiScale.dp(TAB_EDGE_DP))
		var named_px: float = maxf(
			TAB_DP * _dp_px, _tab_names[index].get_minimum_size().x + edges + 2.0 * pad_px
		)
		names_px += named_px
		open_px += named_px if index == tab else bare_px
	var gaps: float = maxi(shown - 1, 0) * roundi(UiScale.dp(TAB_GAP_DP))
	var room: float = _row_room()
	var crowded: bool = shown > NAMED_TABS_MAX and (room <= 0.0 or names_px + gaps > room)
	# Where not even the open tab's name fits beside the others' icons, every tab shows its icon
	# alone (the open one is still the lighter plate with the bar); measured, never by a count.
	var none: bool = crowded and open_px + gaps > room
	var level: int = 2 if none else (1 if crowded else 0)  # Names: all, the open one, none.
	_set_tab_widths(level, shown, edges)
	# The row takes each tab's width rounded up to a whole px: where that overflows the room, the
	# next level (fewer names) is the one that fits.
	while level < 2 and shown > NAMED_TABS_MAX and _tab_row.get_combined_minimum_size().x > room:
		level += 1
		_set_tab_widths(level, shown, edges)


## Shows the names of `level` (0 all, 1 the open tab's, 2 none) and sets the tabs' widths to them.
func _set_tab_widths(level: int, shown: int, edges: float) -> void:
	for index: int in _tabs.size():
		var bare: bool = level == 2 or (level == 1 and index != tab)
		_tab_names[index].visible = not bare
		var wide: float = TAB_BARE_DP if bare else TAB_DP
		if shown > NAMED_TABS_MAX and not bare:  # A named tab is as wide as its name in the borders.
			wide = maxf(
				wide,
				(_tab_names[index].get_minimum_size().x + edges) / _dp_px + 2.0 * TAB_NAME_PAD_DP
			)
		for child: Node in _tabs[index].get_children():
			if child is DpMinSize:
				(child as DpMinSize).min_dp = Vector2(wide, TAB_DP)


## The width the tab row really has, base px: the drawer's less the margins of the pad and the
## panel, from the last `_measure`. The stack's own width is the old layout's right after a turn.
func _row_room() -> float:
	var panel: StyleBox = _backdrop.get_theme_stylebox(&"panel")
	var pad: float = roundi(UiScale.dp(PAD_DP))
	return _rect.size.x - 2.0 * pad - panel.get_margin(SIDE_LEFT) - panel.get_margin(SIDE_RIGHT)


## A tap: an available tile queues one item, a ready structure enters placement mode (plan P86) and
## closes the drawer (also when a placement runs already: it restarts), any other tile shakes.
func _on_chose(tile: ItemTile) -> void:
	match tile.state:
		ItemTile.State.AVAILABLE:
			# An upgrade queues once (the sim drops a second QUEUE): the queued card shakes.
			if tile.tab == World.Tab.RESEARCH and tile.queued > 0:
				tile.shake()
			else:
				_send(Command.queue(_local_player(), tile.type_index))
		ItemTile.State.READY:
			if placement != null and placement.begin(tile.type_index):
				collapse()
		_:
			tile.shake()
			refused.emit(tile.type_index, tile.state)


## A hold on a card (`hold_ms`, final once it fires, ADR 0004; a drag after it does not take it
## back) cancels the last item of its type that is queued, with the refund, units, vehicles and
## structures alike. A card with none queued does nothing. Slots shift after a cancel, so holds wait
## until a snapshot newer than the CANCEL's stamped tick has been read (PlacementController's rule:
## on Android the first snapshot after a hold is published before the Command is drained).
func _on_long_pressed(tile: ItemTile) -> void:
	var snap: MatchSnapshot = null if runner == null else runner.snapshot
	if snap == null or controller == null:
		return
	if _cancelling != null:
		if _cancelling.tick < 0 or snap.tick <= _cancelling.tick:
			return
		_cancelling = null
	var player: int = _local_player()
	var queue: int = player * World.TABS + tile.tab
	var base: int = queue * _queue_slots(snap)
	for slot: int in range(_entry(snap.queue_count, queue) - 1, -1, -1):
		if snap.queue_type[base + slot] == tile.type_index:
			_cancelling = Command.cancel(player, tile.tab, slot)
			_send(_cancelling)
			return


## The grid follows a finger that went beyond the slop on a tile.
func _scroll_by(relative: Vector2) -> void:
	_items.scroll_vertical -= roundi(relative.y)


## The Command goes out through the controller's sink, with the light haptic.
func _send(command: Command) -> void:
	if controller == null:
		return
	controller.command_sink.call(command)
	_buzz()


func _buzz() -> void:
	if HudPrefs.vibrates(controller.settings):
		controller.vibrate.call(controller.settings.haptic_ms)


## The thresholds and timings: the controller's, or the ADR table as PlayerController has it.
func _input_settings() -> InputSettings:
	if controller != null and controller.settings != null:
		return controller.settings
	if _default_settings == null:
		_default_settings = InputSettings.new()
	return _default_settings


## Sizes are dp, so they follow a resize like DpMinSize does. A resize settles the layout: a turn
## during a slide ends it at its target.
func _apply_dp() -> void:
	_measure()
	var gap: int = roundi(UiScale.dp(GAP_DP))
	_hint.inset_px = (UiScale.dp(PAD_DP) - UiScale.dp(ScrollHint.WIDTH_DP)) * 0.5  # In the pad.
	_stack.add_theme_constant_override("separation", gap)
	_tab_row.add_theme_constant_override("separation", roundi(UiScale.dp(TAB_GAP_DP)))
	_grid.add_theme_constant_override("h_separation", gap)
	_grid.add_theme_constant_override("v_separation", gap)
	for button: Button in _tabs:
		# The content stands inside the plate's margins above and below, and inside its border
		# (not its 8 dp margin) at the sides, so "Structures" fits the narrowest panel.
		var plate: StyleBoxFlat = (
			button.get_theme_stylebox(&"normal", TAB_VARIATION) as StyleBoxFlat
		)
		var content: Control = button.get_node("Content")
		content.offset_left = roundi(UiScale.dp(TAB_EDGE_DP))
		content.offset_top = plate.get_margin(SIDE_TOP)
		content.offset_right = -roundi(UiScale.dp(TAB_EDGE_DP))
		content.offset_bottom = -plate.get_margin(SIDE_BOTTOM)
	_grab.visible = _portrait
	_grab.custom_minimum_size.y = UiScale.dp(CLOSE_DP)  # The chevron's row.
	_seat_close()
	for at: int in _tab_icons.size():
		_tab_icons[at].modulate = _tab_tint(_tabs[at].button_pressed)
	var pad: int = roundi(UiScale.dp(PAD_DP))
	_pad.add_theme_constant_override("margin_left", pad)
	_pad.add_theme_constant_override("margin_top", 0)
	_pad.add_theme_constant_override("margin_right", pad + (0 if _portrait else roundi(_edge)))
	# Upright the list runs on to the screen's edge and scrolls under the gesture bar (Michael,
	# 2026-11-05): the panel's own bottom margin is taken back, and the foot room inside the scroll
	# (the old padding, edge and panel margin) lets the last row still clear the strip below the
	# safe rect (the gesture bar).
	var panel_foot: int = roundi(_backdrop.get_theme_stylebox(&"panel").get_margin(SIDE_BOTTOM))
	_pad.add_theme_constant_override("margin_bottom", -panel_foot if _portrait else pad)
	_grid_room.add_theme_constant_override(
		"margin_bottom", pad + roundi(_edge) + panel_foot if _portrait else 0
	)
	_hint.slack_px = _grid_room.get_theme_constant(&"margin_bottom")  # Foot room hides nothing.
	_show_tab()
	_place(true)
	if is_open():
		state_changed.emit()  # `HudLayout.drawer_side_dp` has a new value.


## Seats the close chevron for the orientation: upright the handle row's one child, as wide as it,
## the chevron (its own 48 dp) in the middle; sideways
## a child of the holder, at the panel's left edge and as low as its middle (the holder reaches
## `CLOSE_DP` further left than the panel for it, `_apply_extent`), in the panel's own look.
func _seat_close() -> void:
	var home: Node = _grab if _portrait else self
	if _pull_plate.get_parent() == null:
		add_child(_pull_plate)  # Behind the handle: the panel's own look (`HudPlate`).
	move_child(_pull_plate, 0)
	if _close.get_parent() != home:
		if _close.get_parent() != null:
			_close.get_parent().remove_child(_close)
		home.add_child(_close)
	_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # Upright: the whole row.
	_chevron.rotation = PI / 2.0 if _portrait else 0.0  # Toward the edge it leaves by.


## Reads what the window decides, once per resize: the orientation and the dp, the drawer's rect
## (`HudCorners.place`, the safe rect of `safe_area`) and the screen's edge beyond it. A slide frame
## uses these and asks `UiScale` for nothing.
func _measure() -> void:
	_portrait = HudLayout.is_portrait()
	_dp_px = UiScale.base_px_per_dp()
	var full: Rect2 = get_viewport().get_visible_rect()
	var margin_dp: float = (
		SafeAreaMargin.DEFAULT_MARGIN_DP if safe_area == null else safe_area.margin_dp
	)
	var safe: Rect2 = SafeAreaMargin.rect_inside(full, margin_dp)
	var shown: HudCorners.Shown = HudCorners.Shown.new()
	shown.drawer = true
	_rect = HudCorners.place(safe, _portrait, _dp_px, false, shown)[HudCorners.DRAWER]
	_open_px = _rect.size.y if _portrait else _rect.size.x
	_edge = full.end.y - safe.end.y if _portrait else full.end.x - safe.end.x


## Lays the drawer out for the state: the holder goes to the target's extent, at once when `settle`
## (a resize), the first time, with no slide in the settings or when it is there already, else over
## the slide (the share of `menu_slide_ms` that the distance needs); a request mid-slide starts from
## the extent the drawer has.
func _place(settle: bool) -> void:
	_target = _open_px if is_open() else 0.0
	HudLayout.drawer_side_dp = _open_px / _dp_px if is_open() and not _portrait else 0.0
	var distance: float = absf(_target - _extent)
	var ms: float = float(_slide_ms())
	if settle or not _placed or ms <= 0.0 or distance < 0.5:
		_sliding = false
		_apply_extent(_target)
	else:
		_sliding = true
		_from = _extent
		_elapsed = 0.0
		_duration = ms * distance / _open_px
		_apply_extent(_extent)
	_placed = true


func _slide_ms() -> int:
	return _slide_override if _slide_override >= 0 else _input_settings().menu_slide_ms


## Sets the holder over the part that has slid in and publishes the zone and the top (ADR 0024
## section 4). A frame of the slide is this alone: the metrics are cached, so it asks `UiScale`
## nothing and allocates nothing but the signal's.
func _apply_extent(extent: float) -> void:
	_extent = extent
	visible = extent > 0.0
	var holder: Vector2
	if _portrait:
		position = Vector2(_rect.position.x, _rect.end.y - extent)
		holder = Vector2(_rect.size.x, extent + _edge)
		_backdrop.size = Vector2(_rect.size.x, _rect.size.y + _edge)
		size = holder
		_backdrop.position = Vector2(0.0, holder.y - _backdrop.size.y)
		_close.visible = true
		_pull_plate.visible = false
	else:
		# The close handle, left of the panel, only while the drawer stands fully open: a slide
		# shows as much panel as it has moved, and the handle goes as the close starts.
		var handled: bool = is_open() and extent >= _open_px - 0.5
		var pull: float = CLOSE_DP * _dp_px if handled else 0.0
		position = Vector2(_rect.end.x - extent - pull, _rect.position.y)
		holder = Vector2(extent + _edge + pull, _rect.size.y)
		_backdrop.size = Vector2(_rect.size.x + _edge, _rect.size.y)
		size = holder
		_backdrop.position = Vector2(holder.x - _backdrop.size.x, 0.0)
		_close.visible = handled
		_pull_plate.visible = handled
		_close.size = Vector2(pull, pull)
		_close.position = Vector2(0.0, (holder.y - pull) / 2.0)
		_pull_plate.size = _close.size
		_pull_plate.position = _close.position
	var zone: float = 0.0
	var top: float = INF
	if _portrait:
		zone = extent
		top = _rect.end.y - extent if extent > 0.0 else INF
	HudLayout.bottom_zone_dp = zone / _dp_px
	HudLayout.menu_top_px = top
	if top != _told.x or zone != _told.y:
		_told = Vector2(top, zone)
		zone_changed.emit(top, zone)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		DetachedParts.free_unparented(
			[
				_backdrop,
				_chevron,
				_close,
				_grab,
				_grid,
				_grid_room,
				_hint,
				_items,
				_items_fit,
				_pad,
				_pull_plate,
				_stack,
				_tab_row
			]
		)
		return
