extends GdUnitTestSuite
## The TARGETING kernel against its GDScript twin with leaving rows (plan row P794, ADR 0060
## section 5; ADR 0013 section 4): seeded fields (LayerWorlds.field) with every fourth row driving
## out (`exit_left` from RELEASE_TICK up, so P793's countdown of the steps never frees one first;
## random orders, locks, held targets and navigation as the field draws them), stepped by two
## MatchLoops (the twin and the kernel) with a scripted release of the rows halfway; the state hash
## and the full state agree after every tick. The rules are in tests/sim/test_exit_targeting.gd.

const Rig: GDScript = preload("res://tests/sim/support/targeting_lockstep_rig.gd")
const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const Layers: GDScript = preload("res://tests/sim/support/layer_worlds.gd")
const SALTS: Array[int] = [11, 12, 13, 14]
const TICKS: int = 60
const RELEASE_TICK: int = 30


func test_leaving_rows_stay_in_lockstep_and_are_released() -> void:
	var shooting: int = 0
	var skipped: int = 0
	for salt: int in SALTS:
		var problems: Array[String] = []
		var worlds: Array[World] = Rig.pair(_field.bind(salt), Rig.ONLY, problems)
		assert_array(problems).is_empty()
		var loops: Array[MatchLoop] = []
		for world: World in worlds:
			loops.append(MatchLoop.create(null, "", 0, world))
		for _tick: int in TICKS:
			for index: int in worlds.size():
				var world: World = worlds[index]
				if world.tick == RELEASE_TICK:
					for row: int in world.unit_count():
						world.exit_left[row] = 0
				loops[index].step(world, [])
				if index == 0 and world.tick < RELEASE_TICK:
					for row: int in world.unit_count():
						if world.exit_left[row] > 0:
							assert_int(world.target[row]).is_equal(0)
							skipped += 1
						elif world.target[row] != 0:
							shooting += 1
			var found: String = LockstepRig.difference(worlds[0], worlds[1])
			(
				assert_str(found)
				. override_failure_message("salt %d tick %d" % [salt, worlds[0].tick])
				. is_empty()
			)
	# The scenes reached both sides of the rule.
	assert_int(skipped).is_greater(100)
	assert_int(shooting).is_greater(20)


func _field(salt: int) -> World:
	var world: World = Layers.field(salt)
	for row: int in world.unit_count():
		if row % 4 == 1:
			# Long enough to outlast P793's countdown of the drive-out steps until the release.
			world.exit_left[row] = RELEASE_TICK + row % 3
	return world
