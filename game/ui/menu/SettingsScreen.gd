class_name SettingsScreen
extends MenuScreen
## The Settings screen (plan P526, ADR 0043 section 5; tabs from plan row NS11, ADR 0066 section 5).
## Four tabs on a `MenuTabs` row (icon over word, row 112), each at most three rows so none scrolls:
## - SOUND: Sound and Music steps (saved, and put on `AudioService` at once) and Battle music (plan
##   row M4: opens the `MusicPickerScreen`; only while an in-match track is in the build);
## - VOICES: Voices (the unit voice lines' bus, ADR 0057 section 9), Commander (the commander event
##   lines', its Amendment 1) and Commander voice (ON or OFF);
## - GAME: Vibration (`HudPrefs`) and Reduced effects (`MenuPrefs`; a match reads it at its start,
##   never during one) as one row of two chips, Replay tutorial (a route; never in a battle) and
##   Developer (debug and `dev_menu` builds), which changes to the dev menu scene through
##   `DevRoutes` and needs no route;
## - ACCOUNT: the `PurchaseSlot` (Phase 6's Remove ads / Restore; a VBoxContainer, not a plain
##   Container, so it takes its child's size, and it is hidden and 0 tall while no child shows),
##   Privacy options (only when the consent service says they are required; the tap awaits its form)
##   and Privacy policy (always, row 285: Google Play wants the text within the app), the two side
##   by side where the room is wide. The tab is not built in battle (opened from the pause menu: no
##   purchase slot and no privacy row, Michael, 2026-11-17).
## The main menu opens it (P897); How to play and Licences are in MORE (NS10). A route nobody
## registered leaves its button present and disabled. The saved volume reaches `AudioService` from
## `MenuFlow._ready`; the reduced switch reaches the intro, the menu stack and the next match's
## `LifeSettings` from `MenuFlow` (P526b). No Command, no sim. The back link at the top leaves it
## (the web has no back event, P672a).

const ROW_DP: Vector2 = Vector2(0.0, 48.0)
const TOGGLE_DP: Vector2 = Vector2(88.0, 48.0)
const CHIP_DP: Vector2 = Vector2(56.0, 48.0)
const SLIDER_MIN_DP: float = 120.0  ## A slider stays a usable target however long a name is.
const WIDE_DP: float = 540.0  ## From this measured width a slider row sizes its name to its word.
const MAX_DP: float = 720.0  ## The widest the column grows (a tablet); the floor phone is 592.
const CHIP_GAP_DP: float = 4.0  ## Inside a chip and between two of them: its word needs the room.
const VALUE_DP: Vector2 = Vector2(32.0, 0.0)
const LABEL_DP: Vector2 = Vector2(96.0, 0.0)
const TITLE: String = "SETTINGS"
## The tabs' art under assets/art/svg/icons, in the tabs' order (row 112).
const TAB_ICONS: Array[String] = ["tab_sound", "tab_voices", "tab_game", "tab_account"]
const SOUND: String = "SOUND"
const MUSIC: String = "MUSIC"
const VOICES: String = "VOICES"
const GAME: String = "GAME"
const ACCOUNT: String = "ACCOUNT"
const COMMANDER: String = "COMMANDER"
const COMMANDER_VOICE: String = "COMMANDER VOICE"
const BATTLE_MUSIC: String = "BATTLE MUSIC"
const VIBRATION: String = "VIBRATION"
const REDUCED: String = "REDUCED EFFECTS"
const PRIVACY: String = "PRIVACY OPTIONS"
const POLICY: String = "PRIVACY POLICY"
const REPLAY: String = "REPLAY TUTORIAL"
const DEVELOPER_TEXT: String = "DEVELOPER"
const ON: String = "ON"
const OFF: String = "OFF"

## Tests replace these before the screen is pushed; null means the autoloads.
var routes: MenuRoutes = MenuRoutes.shared
var ad_service: Node = null
var audio: Node = null
## Whether the Developer button shows.
var dev_enabled: Callable = DevRoutes.is_enabled
## Opens the dev menu scene; tests replace it.
var open_dev: Callable = _open_dev
## Whether a match is running (opened from the pause menu); tests replace it.
var in_match: Callable = _in_match

## The tab row and its panes (one per tab, in the tabs' order; the rows of a tab stand in its pane).
var tabs: MenuTabs
var panes: Array[VBoxContainer] = []
var purchase_slot: VBoxContainer
var remove_rows: RemoveAdsRows
var sound_slider: HSlider
var music_slider: HSlider
var voice_slider: HSlider
var commander_slider: HSlider
var commander_toggle: Button
## Opens the Battle music picker (plan row M4); null while no in-match track is in the build.
var match_music_button: Button
var vibration_toggle: Button
var reduced_toggle: Button
var privacy_button: Button
var policy_button: Button
var _privacy_row: BoxContainer
var _pane: VBoxContainer
var _routed: Dictionary[Button, StringName] = {}
var _asking: bool = false
var _built: bool = false


func _ready() -> void:
	top_left = true  # The title and the column stand at the top left, as a `MenuLevel` does.
	super()
	var tree: SceneTree = get_tree()
	audio = audio if audio != null else tree.root.get_node_or_null("AudioService")
	ad_service = ad_service if ad_service != null else tree.root.get_node_or_null("AdService")
	_heading()
	var battle: bool = in_match.call()  # In battle no ACCOUNT tab exists, so no widget lands there.
	var words: PackedStringArray = [tr(SOUND), tr(VOICES), tr(GAME)]
	if not battle:
		words.append(tr(ACCOUNT))
	tabs = MenuTabs.new()
	tabs.name = &"Tabs"
	column.add_child(tabs)
	var icons: Array[Texture2D] = []
	for art: String in TAB_ICONS.slice(0, words.size()):
		icons.append(MenuTabs.icon(art))
	tabs.set_tabs(words, icons)  # Icon over word, the NS8 tab form (row 112).
	tabs.tab_changed.connect(_show_pane)
	for _word: String in words:
		var pane: VBoxContainer = VBoxContainer.new()
		pane.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
		column.add_child(pane)
		panes.append(pane)
	var top: int = _top_step()
	_pane = panes[0]
	var sound: int = _initial(&"Sfx", MenuPrefs.sound_step)
	var music: int = _initial(&"Music", MenuPrefs.music_step)
	sound_slider = _slider(
		SOUND, top, sound, _on_sound, _chip_muted(&"Sfx", sound, MenuPrefs.sound_step)
	)
	music_slider = _slider(
		MUSIC, top, music, _on_music, _chip_muted(&"Music", music, MenuPrefs.music_step)
	)
	var tracks: MusicCatalog = _match_catalog()
	if tracks != null and not tracks.available().is_empty():
		match_music_button = _into_pane(add_button("", _open_music))
		match_music_button.alignment = HORIZONTAL_ALIGNMENT_LEFT  # A row that opens a level.
	_pane = panes[1]
	var voice: int = _initial(&"Voice", MenuPrefs.voice_step)
	voice_slider = _slider(
		VOICES, top, voice, _on_voice, _chip_muted(&"Voice", voice, MenuPrefs.voice_step)
	)
	var commander: int = _initial(&"Commander", MenuPrefs.commander_step)
	commander_slider = _slider(
		COMMANDER,
		top,
		commander,
		_on_commander,
		_chip_muted(&"Commander", commander, MenuPrefs.commander_step)
	)
	commander_toggle = _toggle(COMMANDER_VOICE, _commander_on(), _on_commander_voice)
	_pane = panes[2]
	var chips: HBoxContainer = HBoxContainer.new()
	chips.add_theme_constant_override("separation", roundi(UiScale.dp(2.0 * CHIP_GAP_DP)))
	_pane.add_child(chips)
	vibration_toggle = _toggle(VIBRATION, HudPrefs.haptics_enabled(), _on_vibration, chips)
	reduced_toggle = _toggle(REDUCED, MenuPrefs.reduced_effects(), _on_reduced, chips)
	if not battle:  # A lesson starts a new match: never over the one that is running.
		_route_button(REPLAY, MenuRoutes.TUTORIAL)
	if dev_enabled.call():
		_into_pane(add_button(tr(DEVELOPER_TEXT), func() -> void: open_dev.call()))
	if not battle:
		_pane = panes[3]
		purchase_slot = VBoxContainer.new()
		purchase_slot.name = &"PurchaseSlot"
		purchase_slot.visible = false
		purchase_slot.child_entered_tree.connect(_watch_slot_child)
		purchase_slot.child_exiting_tree.connect(_sync_later)
		_pane.add_child(purchase_slot)
		remove_rows = RemoveAdsRows.new()
		remove_rows.service = ad_service
		purchase_slot.add_child(remove_rows)  # P434: hides itself with no store (or no AdService).
		_privacy_row = BoxContainer.new()
		_privacy_row.name = &"PrivacyRow"
		_pane.add_child(_privacy_row)
		privacy_button = add_button(tr(PRIVACY), _ask_privacy)
		privacy_button.reparent(_privacy_row, false)
		policy_button = add_button(tr(POLICY), _open.bind(MenuRoutes.PRIVACY_POLICY))
		policy_button.reparent(_privacy_row, false)
		_routed[policy_button] = MenuRoutes.PRIVACY_POLICY
	_show_pane(0)
	_fit_labels()
	_place_privacy()
	use_footer()  # The back link: the web has no back event (P672a).
	_built = true
	_listen()
	_refresh()


## The column takes the whole room inside the gaps and the safe area (the NS5 mockup), measured, in
## either orientation; on a tablet it stops at `MAX_DP`, which the smallest phone never reaches.
func _apply() -> void:
	super()
	if column != null and is_inside_tree():  # Covered by a page it opened, it waits for its return.
		column.custom_minimum_size.x = minf(column_room_px(), UiScale.dp(MAX_DP))
		_place_privacy()
		_fit_labels()


## The two privacy buttons side by side where the room is wide, else one over the other.
func _place_privacy() -> void:
	if _privacy_row == null:
		return
	_privacy_row.vertical = column.custom_minimum_size.x < UiScale.dp(WIDE_DP)
	_privacy_row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))


## Where the room is wide (`WIDE_DP`, measured, never the orientation) the name of a slider row is
## as wide as the widest name on its tab plus the gap, and the slider takes the rest of the row;
## narrower, the name and the slider share the row as before. The words are measured as drawn.
func _fit_labels() -> void:
	var wide: bool = column.custom_minimum_size.x >= UiScale.dp(WIDE_DP)
	for pane: VBoxContainer in panes:
		var names: Array[Label] = []
		for row: Node in pane.get_children():
			var name_label: Label = row.get_child(1) as Label if row is HBoxContainer else null
			if name_label != null and row.get_child(row.get_child_count() - 2) is TouchSlider:
				names.append(name_label)
		var widest: float = 0.0
		for name_label: Label in names:
			var font: Font = name_label.get_theme_font("font")
			var size: int = name_label.get_theme_font_size("font_size")
			widest = maxf(widest, font.get_string_size(name_label.text, 0, -1.0, size).x)
		for name_label: Label in names:
			var floor_dp: DpMinSize = name_label.get_child(0) as DpMinSize
			var dp_now: float = UiScale.dp(1.0)
			floor_dp.min_dp.x = (widest / dp_now + GAP_DP) if wide else LABEL_DP.x
			name_label.size_flags_horizontal = (
				Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
			)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _built:
		_listen()  # Back from a screen: the routes may have changed.
		_refresh()
	elif what == NOTIFICATION_EXIT_TREE and _built:
		if routes.changed.is_connected(_refresh):
			routes.changed.disconnect(_refresh)


## Back is refused while a purchase or restore call is open (its rows resume on this screen) and
## while the test version's consent form is on screen over it (Back then belongs to the form). While
## the consent service is only being asked, Back leaves as ever.
func on_back() -> bool:
	if is_inside_tree() and get_tree().get_first_node_in_group(FakeConsentForm.GROUP) != null:
		return true
	return remove_rows != null and remove_rows.is_busy()


func screen_name() -> String:
	return tr(TITLE)


func _listen() -> void:
	if not routes.changed.is_connected(_refresh):
		routes.changed.connect(_refresh)


func _refresh() -> void:
	if match_music_button != null:
		match_music_button.text = tr(BATTLE_MUSIC) + " \u203a"
	for button: Button in _routed:
		button.disabled = not routes.has(_routed[button])
	if privacy_button != null:
		privacy_button.visible = (
			ad_service != null and ad_service.call("is_privacy_options_required")
		)


func _ask_privacy() -> void:
	if _asking or ad_service == null:
		return  # One form at a time.
	_asking = true
	await ad_service.call("show_privacy_options")
	_asking = false
	if is_inside_tree():
		_refresh()  # The answer may change whether the row is needed.


func _top_step() -> int:
	return int(audio.get("settings").steps) if audio != null else 10


## What the bus plays now, so under a chip mute (the pause menu's, which lasts the session, also on
## the main menu after the match) the slider sits at 0 and its label reads OFF: the save is kept and
## a drag unmutes and saves. The saved step, else the top one, with no audio service.
func _initial(bus: StringName, saved: Callable) -> int:
	var step: int = int(audio.call("get_step", bus)) if audio != null else saved.call(_top_step())
	return clampi(step, 0, _top_step())


## The bus plays 0 while a step above 0 is saved, or none is (the chip then turns on to the default
## step): a chip's session mute, not the player's own 0.
func _chip_muted(bus: StringName, step: int, saved: Callable) -> bool:
	return step == 0 and int(saved.call(_default_step(bus))) > 0


## The step a chip turns a bus on to when nothing is saved (`AudioSettings`, as PauseMenu reads it).
func _default_step(bus: StringName) -> int:
	var settings: AudioSettings = audio.get("settings") as AudioSettings if audio != null else null
	if settings == null:
		return _top_step()
	if bus == &"Music":
		return settings.default_music_step
	if bus == &"Commander":
		return settings.default_commander_step
	return settings.default_voice_step if bus == &"Voice" else settings.default_sfx_step


func _on_sound(value: float) -> void:
	_set_label(sound_slider, value)
	MenuPrefs.set_sound_step(int(value))
	if audio != null:
		audio.call("set_sound_step", int(value))


func _on_music(value: float) -> void:
	_set_label(music_slider, value)
	MenuPrefs.set_music_step(int(value))
	if audio != null:
		audio.call("set_step", &"Music", int(value))


func _on_voice(value: float) -> void:
	_set_label(voice_slider, value)
	MenuPrefs.set_voice_step(int(value))
	if audio != null:
		audio.call("set_voice_step", int(value))


func _on_commander(value: float) -> void:
	_set_label(commander_slider, value)
	MenuPrefs.set_commander_step(int(value))
	if audio != null:
		audio.call("set_step", &"Commander", int(value))


## The switch as the service holds it, else as saved.
func _commander_on() -> bool:
	var held: Variant = audio.get("commander_enabled") if audio != null else null
	return held if held is bool else MenuPrefs.commander_voice()


func _on_commander_voice(on: bool) -> void:
	MenuPrefs.set_commander_voice(on)
	_show_state(commander_toggle)
	if audio != null:
		audio.set("commander_enabled", on)


func _on_vibration(on: bool) -> void:
	HudPrefs.set_haptics_enabled(on)
	_show_state(vibration_toggle)


func _on_reduced(on: bool) -> void:
	MenuPrefs.set_reduced_effects(on)
	_show_state(reduced_toggle)
	var stack: MenuStack = get_parent() as MenuStack
	if stack != null:  # The open stack follows at once; a match reads it at its next start.
		stack.reduced = on


func _match_catalog() -> MusicCatalog:
	var settings: AudioSettings = audio.get("settings") as AudioSettings if audio != null else null
	return settings.match_catalog if settings != null else null


func _open_music() -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if stack == null:
		return
	var picker: MusicPickerScreen = MusicPickerScreen.new()
	picker.audio = audio
	picker.in_match = in_match
	stack.push(picker)


func _open(route: StringName) -> void:
	var stack: MenuStack = get_parent() as MenuStack
	if stack != null and routes.has(route):
		stack.push(routes.make(route))


## The slot is hidden, so 0 tall, while no child shows (as the `OfferSlot` is).
func _watch_slot_child(child: Node) -> void:
	var control: Control = child as Control
	if control != null and not control.visibility_changed.is_connected(_sync_later):
		control.visibility_changed.connect(_sync_later)  # The screen re-enters the tree on Back.
	_sync_later()


func _sync_later(_child: Node = null) -> void:
	_sync_slot.call_deferred()  # A child leaving is gone from the list by then.


func _sync_slot() -> void:
	var any: bool = false
	for child: Node in purchase_slot.get_children():
		if child is Control and (child as Control).visible:
			any = true
	purchase_slot.visible = any


## Opens tab `index`'s pane and closes the others.
func _show_pane(index: int) -> void:
	for at: int in panes.size():
		panes[at].visible = at == index


func _in_match() -> bool:
	return MenuFlow.current_runner() != null


func _open_dev() -> void:
	DevRoutes.open(get_tree(), DevRoutes.DEV_MENU_SCENE)


func _route_button(text: String, route: StringName) -> void:
	_routed[_into_pane(add_button(tr(text), _open.bind(route)))] = route


## Moves a row `add_button` put at the column's end into the pane being built.
func _into_pane(control: Button) -> Button:
	control.reparent(_pane, false)
	return control


func _heading() -> void:
	var label: Label = Label.new()
	label.text = tr(TITLE)
	label.theme_type_variation = &"CapsTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(label)


## A row of 48 dp or more: a name, a slider of whole steps and its value (OFF while `muted`).
func _slider(text: String, top: int, value: int, changed: Callable, muted: bool) -> HSlider:
	var row: HBoxContainer = _row(text)
	var slider: TouchSlider = TouchSlider.new()
	slider.theme_type_variation = &"MenuSlider"
	slider.min_value = 0.0
	slider.max_value = float(top)
	slider.step = 1.0
	slider.value = float(value)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_floor(slider, Vector2(SLIDER_MIN_DP, ROW_DP.y))
	row.add_child(slider)
	var number: Label = Label.new()
	number.name = &"Value"
	number.text = tr(OFF) if muted else str(value)  # A chip mute reads like the chip: OFF.
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_floor(number, VALUE_DP)
	row.add_child(number)
	slider.value_changed.connect(changed)
	return slider


func _set_label(slider: HSlider, value: float) -> void:
	(slider.get_parent().get_node("Value") as Label).text = str(int(value))


## A row with a name and a button that reads ON or OFF (the words, never colour alone).
func _toggle(text: String, on: bool, changed: Callable, into: Container = null) -> Button:
	var row: HBoxContainer = _row(text, into)
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_pressed = on
	_floor(button, TOGGLE_DP if into == null else CHIP_DP)
	row.add_child(button)
	_show_state(button)
	button.toggled.connect(changed)
	return button


func _show_state(button: Button) -> void:
	button.text = tr(ON) if button.button_pressed else tr(OFF)
	button.theme_type_variation = &"MenuToggle" if button.button_pressed else &"MenuToggleOff"


## A name and its control; in a chip row (`into`) the row shares the line with its neighbour.
func _row(text: String, into: Container = null) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var gap: float = GAP_DP if into == null else CHIP_GAP_DP
	row.add_theme_constant_override("separation", roundi(UiScale.dp(gap)))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor(row, ROW_DP)
	(into if into != null else _pane).add_child(row)
	var label: Label = Label.new()
	label.text = tr(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_floor(label, LABEL_DP if into == null else Vector2.ZERO)
	row.add_child(label)
	return row


func _floor(control: Control, min_dp: Vector2) -> void:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = min_dp
	control.add_child(floor_dp)
