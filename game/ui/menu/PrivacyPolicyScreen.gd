class_name PrivacyPolicyScreen
extends MenuScreen
## The privacy policy inside the game (row 285; Google Play asks for its text or a link within the
## app): the whole text on pages, so it reads offline and nothing scrolls. Opened from Settings,
## Account, and from the test version's consent form. The back link names where it came from.

const TITLE: String = "PRIVACY POLICY"
const READING_DP: float = 640.0  ## The widest the text gets, as in How to play.

var paged: PagedText
var _plate: PanelContainer


func _ready() -> void:
	top_left = true
	super()
	use_footer()
	paged = PagedText.new()
	paged.heading = tr(TITLE)
	paged.title_variation = &"MenuEyebrow"
	_plate = PanelContainer.new()  # The words stay readable over the picture.
	_plate.theme_type_variation = &"MenuSectionPlate"
	column.add_child(_plate)
	_plate.add_child(paged)
	paged.set_blocks(PrivacyPolicy.blocks(PrivacyPolicy.text()))
	bind_pager(paged)
	show_page(paged.page(), paged.pages())


func screen_name() -> String:
	return tr(TITLE)


func page_room_px() -> Vector2:
	var room: Vector2 = super()
	var edge: Vector2 = _plate_px()
	return Vector2(minf(room.x, UiScale.dp(READING_DP)), room.y) - edge


## The plate is as tall on a short page as on a full one.
func _feed_room() -> void:
	super()
	if _plate != null:
		_plate.custom_minimum_size = paged.room() + _plate_px()


func _plate_px() -> Vector2:
	return (
		_plate.get_theme_stylebox(&"panel").get_minimum_size() if _plate != null else Vector2.ZERO
	)
