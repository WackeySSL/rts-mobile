extends MatchSnapshot
## A published snapshot with the `exit_left` column (ADR 0060 section 2) for the door suite, until
## P791 adds the column to `MatchSnapshot` itself; then this file goes and the suite sets the real
## column. `BuildingDoors.exit_column` reads it by name either way. Not a test suite.

const SELF: String = "res://tests/view/support/door_snap.gd"

var exit_left: PackedInt32Array = PackedInt32Array()


## A copy of `runner`'s World as its published snapshot, every `exit_left` 0, the tick kept.
static func publish(runner: MatchRunner) -> MatchSnapshot:
	var made: MatchSnapshot = (load(SELF) as GDScript).new()
	made.capture(runner.world, null)
	made.match_serial = runner.snapshot.match_serial
	var column: PackedInt32Array = PackedInt32Array()
	column.resize(made.unit_id.size())
	made.set(&"exit_left", column)
	runner.snapshot = made
	return made
