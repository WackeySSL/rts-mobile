extends Node
## TEMPORARY, claude/r255-measure* only: one vehicle on a MOVE through 12 rocket squads that stand and shoot (row 255).
## busy=1: the squads attack a building. args: v=<type>, lay=blob|line|loose, seed, back=0|1 (drive back once).
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const ROSTER: Array[String] = ["light_tank", "heavy_tank", "renew_scout", "renew_tank", "harvester", "renew_tanker", "rocket_squad", "renew_rocket", "headquarters", "renew_hq"]


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


func _play(arg: String) -> void:
	var o: Dictionary = {"v": "light_tank", "lay": "blob", "seed": "1", "back": "0", "n": "1", "busy": "0"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var rng: DetRandom = DetRandom.create(int(o.seed), 48)
	var world: World = Worlds.open(48, 48, ROSTER as Array[String], "res://data/units/")
	world.add_building(1, Worlds.type_of(world, "headquarters"), 1, 44)
	world.add_building(2, Worlds.type_of(world, "renew_hq"), 44, 1)
	var facet: bool = String(o.v).begins_with("renew")
	var ids: PackedInt32Array = PackedInt32Array()
	for at: int in int(o.n):
		ids.append(world.add_unit(1, Worlds.type_of(world, o.v), 10000, 24000 + 1100 * at))
	for at: int in 12:
		var x: int = 20000 + 900 * (at % 3)
		var y: int = 22200 + 900 * (at / 3) + 450
		if o.lay == "line":
			x = 20000
			y = 18600 + 900 * at
		elif o.lay == "loose":
			x = 19000 + 2000 * (at % 3)
			y = 21000 + 2000 * (at / 3)
		world.add_unit(2, Worlds.type_of(world, "rocket_squad" if facet else "renew_rocket"), x + rng.next_int(300) - 150, y + rng.next_int(300) - 150)
	var kills: Array[int] = []
	var wall: int = world.add_building(1, Worlds.type_of(world, "headquarters"), 22, 30)
	var sent: Array[Command] = [Command.move(1, ids, 30000, 24000)]
	if o.busy == "1":  # The squads attack a building beside them (3 tiles off) and do not look at the vehicle.
		var squads: PackedInt32Array = PackedInt32Array()
		for row: int in world.unit_count():
			if world.owner[row] == 2 and world.type_speed[world.type_index[row]] > 0:
				squads.append(world.unit_id[row])
		sent.append(Command.attack(2, squads, wall))
	for command: Command in sent:
		command.tick = world.tick
	var dead: int = 0
	var back: bool = false
	while world.tick < 900:
		Sim.step(world, sent)
		sent = [] as Array[Command]
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			if world.events[at] == World.Event.CRUSHED:
				kills.append(world.tick)
		var alive: int = 0
		for id: int in ids:
			alive += int(world.index_of(id) >= 0)
		if alive == 0:
			dead = world.tick
			break
		var row: int = world.index_of(ids[0]) if world.index_of(ids[0]) >= 0 else -1
		if row >= 0 and world.order[row] == World.Order.IDLE:
			if o.back == "0" or back:
				break
			back = true
			var home: Command = Command.move(1, ids, 10000, 24000)
			home.tick = world.tick
			sent = [home]
	print("D " + JSON.stringify({"arg": arg, "kills": kills.size(), "first": kills[0] if kills.size() > 0 else 0, "last": kills[-1] if kills.size() > 0 else 0, "dead": dead, "tick": world.tick}))
