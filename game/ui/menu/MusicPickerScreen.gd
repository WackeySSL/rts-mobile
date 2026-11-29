class_name MusicPickerScreen
extends MenuScreen
## The Battle music picker (plan row M4), pushed from Settings: Shuffle (the default) and every
## in-match track of the catalog that is in the build, one row each with an ON/OFF button (the
## words, never colour alone). The choice is saved in `MenuPrefs` and put on `AudioService`. In a
## match the running music changes at once, which is the preview; in the menu a tap plays the
## track over the menu music, and the menu music returns when the screen closes or Shuffle is
## chosen. A long list scrolls (MenuScreen). No Command, no sim.

const ROW_DP: Vector2 = Vector2(0.0, 48.0)
const TOGGLE_DP: Vector2 = Vector2(88.0, 48.0)
const LABEL_DP: Vector2 = Vector2(96.0, 0.0)
const TITLE: String = "BATTLE MUSIC"
const SHUFFLE_TEXT: String = "SHUFFLE"
const ON: String = "ON"
const OFF: String = "OFF"
const MENU_TRACK: StringName = &"menu"

## Tests replace these before the screen is pushed; null means the autoload and its catalog.
var audio: Node = null
var catalog: MusicCatalog = null
var in_match: Callable = func() -> bool: return MenuFlow.current_runner() != null
## Option id -> its button.
var options: Dictionary[StringName, Button] = {}

var _group: ButtonGroup = ButtonGroup.new()
var _previewing: bool = false


func _ready() -> void:
	super()
	audio = audio if audio != null else get_tree().root.get_node_or_null("AudioService")
	if catalog == null and audio != null:
		catalog = (audio.get("settings") as AudioSettings).match_catalog
	var label: Label = Label.new()
	label.text = tr(TITLE)
	label.theme_type_variation = &"CapsTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var chosen: StringName = chosen_id(catalog)
	_option(MatchMusic.SHUFFLE, tr(SHUFFLE_TEXT), chosen)
	if catalog != null:
		for track: MusicTrackDef in catalog.available():
			_option(track.id, track.title.to_upper(), chosen)
	use_footer()


func _exit_tree() -> void:
	_end_preview()


func screen_name() -> String:
	return tr(TITLE)


## The saved choice when its track is in the build, else Shuffle.
static func chosen_id(from: MusicCatalog) -> StringName:
	var id: StringName = MenuPrefs.match_music()
	return id if from != null and from.find(id) != null else MatchMusic.SHUFFLE


func _choose(id: StringName) -> void:
	MenuPrefs.set_match_music(id)
	for key: StringName in options:
		_show_state(options[key])
	var music: MatchMusic = audio.get("match_music") as MatchMusic if audio != null else null
	if music == null:
		return
	music.set_choice(id)
	if in_match.call():
		return  # The running match music has already changed: that is the preview.
	if id == MatchMusic.SHUFFLE:
		_end_preview()
	elif music.preview(id):
		_previewing = true


func _end_preview() -> void:
	if _previewing and audio != null and is_instance_valid(audio):
		audio.call(&"play_music", MENU_TRACK)
	_previewing = false


func _option(id: StringName, text: String, chosen: StringName) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))
	_floor(row, ROW_DP)
	column.add_child(row)
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_floor(label, LABEL_DP)
	row.add_child(label)
	var button: Button = Button.new()
	button.name = StringName("Option_" + String(id))
	button.toggle_mode = true
	button.button_group = _group
	button.button_pressed = id == chosen
	_floor(button, TOGGLE_DP)
	row.add_child(button)
	options[id] = button
	_show_state(button)
	button.pressed.connect(_choose.bind(id))


func _show_state(button: Button) -> void:
	button.text = tr(ON) if button.button_pressed else tr(OFF)
	button.theme_type_variation = &"MenuToggle" if button.button_pressed else &"MenuToggleOff"


func _floor(control: Control, min_dp: Vector2) -> void:
	var floor_dp: DpMinSize = DpMinSize.new()
	floor_dp.min_dp = min_dp
	control.add_child(floor_dp)
