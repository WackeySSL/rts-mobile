extends BuildingLayer
## The reference of plan P893a's same-picture suite (`tests/view/test_p893_same_picture.gd`):
## the methods P893a changed, with their bodies from before it (OldBuildings). Not a suite.

const OldDoors: GDScript = preload("res://tests/view/support/p893_old/old_doors.gd")
const OldDeploy: GDScript = preload("res://tests/view/support/p893_old/old_deploy.gd")


func _init() -> void:
	_doors = OldDoors.new()
	_deploy = OldDeploy.new()
