extends MenuScreen
## A test stage for `PagedText` (plan row NS7): a `MenuScreen` with its footer, a title above the
## text and the pager bound. `blocks` is set before the screen is pushed. Nothing in the game uses
## this; How to play adopts the component in a later row.

var blocks: Array[PagedText.Block] = []
var text: PagedText
var title: Label


func screen_name() -> String:
	return "STAGE"


func _ready() -> void:
	super()
	title = Label.new()
	title.text = "STAGE"
	column.add_child(title)
	text = PagedText.new()
	column.add_child(text)
	text.set_blocks(blocks)
	use_footer()
	bind_pager(text, title.get_combined_minimum_size().y + UiScale.dp(GAP_DP))
