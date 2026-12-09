extends GdUnitTestSuite
## `GuideModalDock.dock_over_modal` (row 113): a modal with free room gives the free rect; a modal
## that fills the safe rect gives the fallback dock, on the opaque plate.

const VIEW: Vector2 = Vector2(1280.0, 720.0)
const SAFE: Rect2 = Rect2(20.0, 20.0, 1240.0, 680.0)
const DP: float = 1.0
const DOCK: Rect2 = Rect2(900.0, 100.0, 300.0, 400.0)

var _host: Control
var _fit: GuideCardFit
var _settings: GuideSettingsDef = load("res://data/tutorial/guide_settings.tres")


func before_test() -> void:
	_host = auto_free(Control.new())
	add_child(_host)
	_fit = GuideCardFit.new()
	_fit.build(&"PauseCard")
	_host.add_child(_fit.card)
	_fit.prompt.text = "Tap the button."


func _visible_rect(control: Control) -> Rect2:
	return control.get_global_rect()


func _no_band() -> Rect2:
	return Rect2()


func _stand(modal: Node, plate: GuideModalDock.Plate, roomy: bool = true) -> Rect2:
	return GuideModalDock.dock_over_modal(
		plate, modal, roomy, DOCK, SAFE, VIEW, DP, false, _settings, _fit, _visible_rect, _no_band
	)


func test_a_modal_with_free_room_gives_the_free_rect() -> void:
	var modal: Control = Control.new()
	_host.add_child(modal)
	var panel: Panel = Panel.new()  # A small menu panel in a corner leaves the rest free.
	panel.position = Vector2(30.0, 30.0)
	panel.size = Vector2(200.0, 200.0)
	modal.add_child(panel)
	var plate: GuideModalDock.Plate = GuideModalDock.Plate.new()
	var stood: Rect2 = _stand(modal, plate)
	assert_bool(stood.has_area()).is_true()
	assert_that(stood).is_not_equal(DOCK)
	assert_bool(SAFE.encloses(stood)).is_true()
	assert_bool(stood.grow(8.0 * DP - 0.01).intersects(panel.get_global_rect())).is_false()
	assert_bool(plate.opaque).is_false()


func test_a_modal_that_fills_the_safe_rect_gives_the_fallback_dock() -> void:
	var modal: Control = Control.new()
	_host.add_child(modal)
	var panel: Panel = Panel.new()
	panel.position = Vector2(10.0, 10.0)
	panel.size = Vector2(1260.0, 700.0)  # Over the safe rect, short of the whole view.
	modal.add_child(panel)
	var plate: GuideModalDock.Plate = GuideModalDock.Plate.new()
	assert_that(_stand(modal, plate)).is_equal(DOCK)
	assert_bool(plate.opaque).is_true()


func test_no_modal_gives_the_dock_and_a_clear_plate() -> void:
	var plate: GuideModalDock.Plate = GuideModalDock.Plate.new()
	plate.opaque = true
	assert_that(_stand(null, plate)).is_equal(DOCK)
	assert_bool(plate.opaque).is_false()


func _full_modal() -> Control:
	var modal: Control = Control.new()
	_host.add_child(modal)
	var panel: Panel = Panel.new()
	panel.position = Vector2(10.0, 10.0)
	panel.size = Vector2(1260.0, 700.0)  # No free room anywhere.
	modal.add_child(panel)
	return modal


## NS20: a menu button reaches into the dock from the scope-side: the card ends 8 dp before it.
func test_a_button_reaching_into_the_dock_cuts_the_card_short_of_it() -> void:
	var modal: Control = _full_modal()
	var button: Button = Button.new()
	button.position = Vector2(1150.0, 150.0)
	button.size = Vector2(100.0, 48.0)
	modal.add_child(button)
	var plate: GuideModalDock.Plate = GuideModalDock.Plate.new()
	var stood: Rect2 = _stand(modal, plate)
	assert_float(stood.position.x).is_equal(DOCK.position.x)
	assert_float(stood.end.x).is_equal(button.position.x - 8.0 * DP)
	assert_float(stood.size.x).is_less(DOCK.size.x)
	assert_float(stood.size.y).is_equal(DOCK.size.y)
	assert_bool(plate.opaque).is_true()


func test_with_no_room_the_dock_is_returned_as_it_is() -> void:
	var modal: Control = _full_modal()
	var button: Button = Button.new()
	button.position = Vector2(1150.0, 150.0)
	button.size = Vector2(100.0, 48.0)
	modal.add_child(button)
	var plate: GuideModalDock.Plate = GuideModalDock.Plate.new()
	assert_that(_stand(modal, plate, false)).is_equal(DOCK)
	assert_bool(plate.opaque).is_true()  # A modal holds the target: the plate is opaque.
