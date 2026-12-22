class_name UnlockNote
extends HBoxContainer
## One line on what a rank opens (row 273): an open padlock and the words in the ok green (OPEN), a
## closed padlock and dim words (LOCKED), or dim words alone (PLAIN: a rank that opens nothing).
## With no words the line keeps its height, so a card does not move when the words go.

enum Look { OPEN, LOCKED, PLAIN }

const LOCK_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock.svg")
const OPEN_ART: Texture2D = preload("res://assets/art/svg/icons/glyph_lock_open.svg")
const TOKENS: StringName = &"HudTokens"
const GLYPH_DP: float = 16.0
const GAP_DP: float = 6.0

## True: the words stand on as many lines as they have words, so the note is narrow.
var wrapped: bool = false:
	set(value):
		wrapped = value
		label.text = _shown()
var label: Label = Label.new()
var glyph: TextureRect = TextureRect.new()

var _words: String = ""


func _init() -> void:
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.visible = false
	add_child(glyph)
	label.theme_type_variation = &"RankNote"
	add_child(label)


func _ready() -> void:
	apply_dp()


func apply_dp() -> void:
	glyph.custom_minimum_size = UiScale.dp_vec(GLYPH_DP, GLYPH_DP)
	add_theme_constant_override("separation", roundi(UiScale.dp(GAP_DP)))


func show_note(words: String, look: Look) -> void:
	var open: bool = look == Look.OPEN
	_words = words
	label.text = _shown()
	label.theme_type_variation = &"RankNoteOpen" if open else &"RankNote"
	glyph.visible = words != "" and look != Look.PLAIN
	glyph.texture = OPEN_ART if open else LOCK_ART
	_tint()


func _shown() -> String:
	return "\n".join(_words.split(" ", false)) if wrapped else _words


## The padlock's colour is the words' token; read again when the theme arrives (a note filled before
## it is in the tree has none).
func _tint() -> void:
	var open: bool = glyph.texture == OPEN_ART
	glyph.modulate = get_theme_color(&"ok" if open else &"text_dim", TOKENS)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_tint()
