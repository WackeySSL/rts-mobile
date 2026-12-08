class_name MusicPickerScreen
extends MenuScreen
## The Battle music playlist (plan row M4, Michael 2026-11-29), pushed from Settings: one row per
## in-match track that is in the build, with its title, a PLAY button and an ON/OFF button (shape
## and word, never colour alone). PLAY lets you hear the track before you choose: the row that
## plays reads STOP, and tapping it again stops, another PLAY switches. In the menu the menu music
## returns when the preview stops or the screen closes; in a match PLAY plays that track now and
## STOP moves on to the next ON one. ON/OFF picks the tracks of the match rotation (all ON by
## default, saved in `MenuPrefs`); the last ON track cannot be switched OFF, a note says why (it
## takes the title's place, so the room under it never changes). The rows stand on a `PagedList`
## (NS12): as many columns and rows as the measured room holds, the rest on more pages, and the
## footer pager shows only above one page. It never scrolls. No Command, no sim.

const ROW_DP: Vector2 = Vector2(0.0, 48.0)
const PLAY_DP: Vector2 = Vector2(72.0, 48.0)
const TOGGLE_DP: Vector2 = Vector2(64.0, 48.0)
const LABEL_DP: Vector2 = Vector2(64.0, 0.0)
const COLUMN_DP: float = 280.0  ## The least width of a column of rows.
const TITLE: String = "BATTLE MUSIC"
const PLAY: String = "▶ PLAY"
const STOP: String = "■ STOP"
const ON: String = "ON"
const OFF: String = "OFF"
const KEEP_ONE: String = "KEEP AT LEAST ONE TRACK ON"
const MENU_TRACK: StringName = &"menu"

## Tests replace these before the screen is pushed; null means the autoload and its catalog.
var audio: Node = null
var catalog: MusicCatalog = null
var in_match: Callable = func() -> bool: return MenuFlow.current_runner() != null
## Track id -> its ON/OFF button, and its PLAY button.
var toggles: Dictionary[StringName, Button] = {}
var plays: Dictionary[StringName, Button] = {}
var note: Label
var list: PagedList

var _title: Label
var _head: MarginContainer

## The track the menu preview plays; empty when none does (in a match the deck's track counts).
var _previewing: StringName = &""
var _shown: StringName = &""


func _ready() -> void:
	super()
	audio = audio if audio != null else get_tree().root.get_node_or_null("AudioService")
	if catalog == null and audio != null:
		catalog = (audio.get("settings") as AudioSettings).match_catalog
	_head = MarginContainer.new()  # Title and note share one cell: the note hides the title.
	column.add_child(_head)
	_title = Label.new()
	_title.text = tr(TITLE)
	_title.theme_type_variation = &"CapsTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.add_child(_title)
	note = Label.new()
	note.text = tr(KEEP_ONE)
	note.theme_type_variation = &"MenuLockNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.visible = false
	_head.add_child(note)
	var off: Array[StringName] = MenuPrefs.match_music_off()
	var rows: Array[Control] = []
	if catalog != null:
		for track: MusicTrackDef in catalog.available():
			rows.append(_row(track, not off.has(track.id)))
	list = PagedList.new()
	list.min_column_dp = COLUMN_DP
	column.add_child(list)
	list.set_items(rows)
	use_footer()
	list.page_changed.connect(_on_page_changed)
	bind_pager(list, _reserved_px())
	_on_page_changed(list.page(), list.pages())
	_show_playing()


func _process(_delta: float) -> void:
	if _music() != null and _playing() != _shown:
		_show_playing()  # In a match the rotation moves on by itself.


func _exit_tree() -> void:
	if not _previewing.is_empty() and audio != null and is_instance_valid(audio):
		audio.call(&"play_music", MENU_TRACK)
	_previewing = &""


func screen_name() -> String:
	return tr(TITLE)


## "n OF m ON" for the Settings entry: the ON tracks among those in the build.
static func summary(from: MusicCatalog) -> String:
	var off: Array[StringName] = MenuPrefs.match_music_off()
	var tracks: Array[MusicTrackDef] = from.available() if from != null else []
	var on: int = tracks.filter(func(t: MusicTrackDef) -> bool: return not off.has(t.id)).size()
	return "%d OF %d ON" % [on if on > 0 else tracks.size(), tracks.size()]


## The room under the title, inside the column: what the list may not use.
func _reserved_px() -> float:
	return _head.get_combined_minimum_size().y + UiScale.dp(GAP_DP)


func _apply() -> void:
	super()
	if list != null:
		list.reserved_px = _reserved_px()


func _on_page_changed(_page: int, pages: int) -> void:
	pager.visible = pages > 1


func _show_note(shown: bool) -> void:
	note.visible = shown
	_title.text = "" if shown else tr(TITLE)  # An empty label still holds its line.


func _music() -> MatchMusic:
	return audio.get("match_music") as MatchMusic if audio != null else null


func _playing() -> StringName:
	var music: MatchMusic = _music()
	return music.playing() if music != null and in_match.call() else _previewing


func _on_play(id: StringName) -> void:
	var music: MatchMusic = _music()
	if music == null:
		return
	if _playing() == id:  # STOP.
		if in_match.call():
			music.start()  # The next ON track.
		else:
			_previewing = &""
			audio.call(&"play_music", MENU_TRACK)
	elif music.play_now(id) or not in_match.call():
		_previewing = &"" if in_match.call() else id
	_show_playing()


func _on_toggle(_on: bool, id: StringName) -> void:
	var off: Array[StringName] = []
	for key: StringName in toggles:
		if not toggles[key].button_pressed:
			off.append(key)
	if off.size() == toggles.size():  # The last ON track: refused.
		toggles[id].set_pressed_no_signal(true)
		_show_state(toggles[id])
		_show_note(true)
		return
	_show_note(false)
	_show_state(toggles[id])
	for id_off: StringName in MenuPrefs.match_music_off():
		if not toggles.has(id_off):
			off.append(id_off)  # A track not in this build keeps its saved state.
	MenuPrefs.set_match_music_off(off)
	if _music() != null:
		_music().set_off(off)


func _row(track: MusicTrackDef, on: bool) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_floor(row, ROW_DP)
	var label: Label = Label.new()
	label.text = track.title.to_upper()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_floor(label, LABEL_DP)
	row.add_child(label)
	var play: Button = Button.new()
	play.name = StringName("Play_" + String(track.id))
	play.theme_type_variation = &"MenuToggleOff"  # A quiet chip; the shape and word say PLAY.
	_floor(play, PLAY_DP).applied.connect(
		_pin_width.bind(play, {tr(PLAY): &"MenuToggleOff", tr(STOP): &"MenuToggleOff"})
	)
	row.add_child(play)
	plays[track.id] = play
	play.pressed.connect(_on_play.bind(track.id))
	var toggle: Button = Button.new()
	toggle.name = StringName("Toggle_" + String(track.id))
	toggle.toggle_mode = true
	toggle.button_pressed = on
	_floor(toggle, TOGGLE_DP).applied.connect(
		_pin_width.bind(toggle, {tr(ON): &"MenuToggle", tr(OFF): &"MenuToggleOff"})
	)
	row.add_child(toggle)
	toggles[track.id] = toggle
	_show_state(toggle)
	toggle.toggled.connect(_on_toggle.bind(track.id))
	return row


func _show_playing() -> void:
	_shown = _playing()
	for id: StringName in plays:
		plays[id].text = tr(STOP) if id == _shown else tr(PLAY)


func _show_state(button: Button) -> void:
	button.text = tr(ON) if button.button_pressed else tr(OFF)
	button.theme_type_variation = &"MenuToggle" if button.button_pressed else &"MenuToggleOff"


## Every row's buttons as wide as their widest look (word and chip), so the columns line up
## whatever each reads.
func _pin_width(button: Button, looks: Dictionary) -> void:
	var text: String = button.text
	var variation: StringName = button.theme_type_variation
	var widest: float = button.custom_minimum_size.x
	for word: String in looks:
		button.text = word
		button.theme_type_variation = looks[word]
		widest = maxf(widest, button.get_minimum_size().x)
	button.text = text
	button.theme_type_variation = variation
	button.custom_minimum_size.x = ceilf(widest)


func _floor(control: Control, min_dp: Vector2) -> DpMinSize:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = min_dp
	control.add_child(floor_dp)
	return floor_dp
