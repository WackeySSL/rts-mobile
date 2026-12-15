extends "res://tests/ai/test_ai_exit_pockets.gd"
## Every case of `test_ai_exit_pockets.gd` again with the pocket guard at the shipped value (plan
## row 210), so the earlier guarantees hold on the config that ships.


func _pockets() -> int:
	return Rig.level_of("normal").exit_guard_pockets
