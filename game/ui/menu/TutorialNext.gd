class_name TutorialNext
extends MenuScreen
## The step after Basics (TUT1): a clear call to action, "Play your first match (Easy)", with the
## lesson list as the secondary choice. The match starts through `MenuFlow.start_match` with the
## setup `TutorialStart.first_match_setup` builds from the skirmish menu's own builder, so the sim
## sees an ordinary skirmish. No ad is touched here. No Command, no sim.

const TITLE_KEY: StringName = &"tutorial.next.title"
const BODY_KEY: StringName = &"tutorial.next.body"
const PLAY_KEY: StringName = &"tutorial.next.play"
const LESSONS_KEY: StringName = &"tutorial.next.lessons"
## Every key the screen reads (the lesson-data test checks each has its words).
const KEYS: Array[StringName] = [TITLE_KEY, BODY_KEY, PLAY_KEY, LESSONS_KEY]
const HEADING_VARIATION: StringName = &"CapsTitle"
const PLAY_VARIATION: StringName = &"MenuPrimary"
const PLAY_DP: Vector2 = Vector2(0.0, 64.0)

## Tests inject the flow and the stack before the screen is pushed; null means the autoload and
## the parent stack.
var flow: Node = null
var play: Button
var lessons: Button

var heading: Label
var body: Label

var _starting: bool = false


func _ready() -> void:
	super()
	TutorialText.register()
	heading = Label.new()
	heading.text = tr(TITLE_KEY).to_upper()
	heading.theme_type_variation = HEADING_VARIATION
	column.add_child(heading)
	body = Label.new()
	body.text = tr(BODY_KEY)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	play = add_button(tr(PLAY_KEY), _on_play)
	play.theme_type_variation = PLAY_VARIATION  # The same look as the skirmish START.
	(play.find_children("*", "DpMinSize", false, false)[0] as DpMinSize).min_dp = PLAY_DP
	lessons = add_button(tr(LESSONS_KEY), _on_lessons)
	use_footer()
	get_viewport().size_changed.connect(_layout)
	_layout()


## Upright the block (title, text, buttons) is centred in the free area and its text centre-aligned;
## sideways it stays at the top with left-aligned text. Decided by the viewport's aspect.
func _layout() -> void:
	if not is_inside_tree():
		return
	var portrait: bool = UiScale.is_portrait_size(Vector2i(get_viewport().get_visible_rect().size))
	var fill: int = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_SHRINK_BEGIN
	var holder: Control = scroll.get_child(0) as Control  # The gap box; its child centres the column.
	holder.size_flags_vertical = fill
	(column.get_parent() as Control).size_flags_vertical = fill
	var align: HorizontalAlignment = (
		HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
	)
	heading.horizontal_alignment = align
	body.horizontal_alignment = align


## Back does nothing while the match starts.
func on_back() -> bool:
	return _starting


func screen_name() -> String:
	return tr(TITLE_KEY).capitalize()


func _on_play() -> void:
	if _starting:
		return
	var flow_node: Node = flow if flow != null else MenuFlow
	var setup: MatchSetup = TutorialStart.first_match_setup(int(flow_node.seed_source.call()))
	if setup == null:
		push_warning("TutorialNext: no first match could be built")
		return
	_starting = true
	play.disabled = true
	lessons.disabled = true
	var error: Error = await flow_node.start_match(setup) as Error
	if error != OK:
		push_warning("TutorialNext: the match did not start (%s)" % error_string(error))
		_starting = false
		if is_inside_tree():
			play.disabled = false
			lessons.disabled = false


## The lesson list takes this screen's place, so Back from it returns to the main menu.
func _on_lessons() -> void:
	if _starting:
		return
	var stack: MenuStack = get_parent() as MenuStack
	var next: MenuScreen = MenuRoutes.shared.make(MenuRoutes.TUTORIAL)
	if stack != null and next != null:
		stack.replace(next)
