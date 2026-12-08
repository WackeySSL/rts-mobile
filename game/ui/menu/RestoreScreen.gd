class_name RestoreScreen
extends MenuScreen
## What Continue shows while the match is played again (ADR 0042 section 6, plan P515): an opaque
## screen with a progress bar and Cancel. It starts `MenuFlow.continue_match()` once, follows the
## `Restorer`'s `progressed` and asks `MenuFlow.cancel_restore()` on Cancel (the file stays). On
## success the match replaces the menu; on a failure the menu comes back with a notice.

const MenuFlowScript: GDScript = preload("res://game/ui/menu/menu_flow_service.gd")

## Tests inject a flow before the screen is pushed; null means the MenuFlow autoload.
var flow: MenuFlowScript = null

var _bar: ProgressBar
var _started: bool = false


func _ready() -> void:
	super()
	MainMenuText.register()
	var title: Label = Label.new()
	title.text = tr(MainMenuText.RESTORING)
	title.theme_type_variation = &"MenuTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	_bar = ProgressBar.new()
	_bar.theme_type_variation = &"MenuXpBar"
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = UiScale.dp(RankScreen.XP_BAR_DP)
	column.add_child(_bar)
	flow = flow if flow != null else (MenuFlow as MenuFlowScript)
	add_button(tr(MainMenuText.RESTORE_CANCEL), flow.cancel_restore)
	flow.restore_started.connect(_on_started)
	if not _started:
		_started = true
		flow.continue_match()  # A coroutine nobody awaits: this screen is gone when it ends.


## Back stops the restore like Cancel; the file stays.
func on_back() -> bool:
	flow.cancel_restore()
	return true


func _exit_tree() -> void:
	if flow != null and flow.restore_started.is_connected(_on_started):
		flow.restore_started.disconnect(_on_started)


func _on_started(restorer: Restorer) -> void:
	restorer.progressed.connect(_on_progress)


func _on_progress(done: int, total: int) -> void:
	_bar.max_value = maxi(total, 1)
	_bar.value = done
