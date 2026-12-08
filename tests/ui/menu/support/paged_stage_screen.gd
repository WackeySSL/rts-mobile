extends MenuScreen
## A test stage for `PagedList` and the footer pager (plan row NS6): `count` stub rows in a
## `PagedList` on a `MenuScreen` with its footer, a title above the list and the pager bound.
## Nothing in the game uses this; the real screens adopt the component in later rows.

var count: int = 20
var list: PagedList
var title: Label


func screen_name() -> String:
	return "STAGE"


func _ready() -> void:
	super()
	title = Label.new()
	title.text = "STAGE"
	column.add_child(title)
	list = PagedList.new()
	column.add_child(list)
	var items: Array[Control] = []
	for i: int in count:
		var item: Button = Button.new()
		item.theme_type_variation = &"MenuItem"
		item.text = "ITEM %d" % (i + 1)
		item.name = &"Item%d" % (i + 1)
		items.append(item)
	list.set_items(items)
	use_footer()
	# The title and the column's gap sit above the list inside the same room.
	bind_pager(list, title.get_combined_minimum_size().y + UiScale.dp(GAP_DP))
