extends MenuScreen
## A test stage for `MenuTabs` (plan row NS8): a title, the tab row in the column, the open tab's
## word under it, and `extra` stub buttons below (a column too tall for a short window, for the
## scroll cue). Nothing in the game uses this; the real screens adopt the row in later rows.

const WORDS: PackedStringArray = ["SOUND", "VOICES", "GAME", "ACCOUNT", "TROPHIES"]
const RANK_WORDS: PackedStringArray = ["RANK", "TROPHIES", "RECORD"]
## Stand-in icons from the icon folder, one per tab (the real set comes from art-director).
const ICONS: Array[String] = [
	"glyph_alert", "glyph_star", "glyph_vibration", "glyph_lock", "glyph_credits"
]

var tab_count: int = 4
var extra: int = 0
var tabs: MenuTabs
var open_word: Label


func screen_name() -> String:
	return "STAGE"


func _ready() -> void:
	super()
	var title: Label = Label.new()
	title.text = "SETTINGS"
	column.add_child(title)
	tabs = MenuTabs.new()
	tabs.name = &"Tabs"
	column.add_child(tabs)
	var icons: Array[Texture2D] = []
	for index: int in tab_count:
		icons.append(MenuTabs.icon(ICONS[index]))
	tabs.set_tabs(words(), icons)
	open_word = Label.new()
	column.add_child(open_word)
	tabs.tab_changed.connect(_show)
	_show(0)
	for index: int in extra:
		add_button("ROW %d" % (index + 1), func() -> void: pass)
	use_footer()


## Three tabs are Rank's, four and five are Settings' (the fifth is a stand-in).
func words() -> PackedStringArray:
	return RANK_WORDS if tab_count == 3 else WORDS.slice(0, tab_count)


func _show(index: int) -> void:
	open_word.text = "OPEN: " + words()[index]
