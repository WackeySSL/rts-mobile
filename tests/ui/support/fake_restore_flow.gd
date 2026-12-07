extends "res://game/ui/menu/menu_flow_service.gd"
## A MenuFlow for the restore screen's tests (plan row NS4). Not a suite and never added to the
## tree. `continue_match` and `cancel_restore` only count, so the screen under test starts and
## stops no real restore and reads no resume file.

var continues: int = 0
var cancels: int = 0


func continue_match() -> Error:
	continues += 1
	return OK


func cancel_restore() -> void:
	cancels += 1
