extends DockView
## A `DockView` that says row `row` is at a dock (`test_rig_calm.gd`), -1 for none. Not a suite.

var row: int = -1


func begin(
	snap: MatchSnapshot,
	world_sort: WorldSort,
	player: int,
	now_ms: float,
	life: LifeSettings,
	reveal: bool = false
) -> void:
	super(snap, world_sort, player, now_ms, life, reveal)
	if row >= 0:
		touched[row] = 1
