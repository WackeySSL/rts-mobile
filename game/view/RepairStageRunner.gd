class_name RepairStageRunner
extends MatchRunner
## The match runner of a gallery `RepairStage` (plan P281): it only says the fraction through the
## tick the stage's demo clock is at, as `MatchRunner.alpha()` does in a match. View only.

var fraction: float = 0.0


func alpha() -> float:
	return fraction
