extends Node
## TEMPORARY, claude/r255-measure* only: vehicles on a MOVE through 12 squads that stand and shoot (row 255), shipped rules.
## args: v=<type>, foe=rocket|rifle, n=vehicles, back=1 (turn round and go through once more), busy=1 (the squads attack a
## building and do not look at the vehicle), dmg=<crush_damage>, seed.
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const ROSTER: Array[String] = ["light_tank", "heavy_tank", "renew_scout", "renew_tank", "harvester", "renew_tanker", "rocket_squad", "renew_rocket", "rifle_squad", "renew_rifle", "headquarters", "renew_hq"]
const FOES: Dictionary[String, Array] = {"rocket": ["renew_rocket", "rocket_squad"], "rifle": ["renew_rifle", "rifle_squad"]}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


## The shipped rules on a world that the test helper made with its own.
func _ship(world: World) -> void:
	var rules: Resource = load("res://data/rules.tres")
	for info: Dictionary in rules.get_property_list():
		var name_of: String = info["name"]
		if int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(info["type"]) == TYPE_INT and name_of in world:
			world.set(name_of, rules.get(name_of))


func _play(arg: String) -> void:
	var o: Dictionary = {"v": "light_tank", "foe": "rocket", "seed": "1", "back": "0", "n": "1", "busy": "0", "dmg": "20"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var rng: DetRandom = DetRandom.create(int(o.seed), 48)
	var world: World = Worlds.open(48, 48, ROSTER as Array[String], "res://data/units/")
	_ship(world)
	world.add_building(1, Worlds.type_of(world, "headquarters"), 1, 44)
	world.add_building(2, Worlds.type_of(world, "renew_hq"), 44, 1)
	var type: int = Worlds.type_of(world, o.v)
	world.type_crush_damage[type] = int(o.dmg)
	var foe: String = FOES[o.foe][1 if String(o.v).begins_with("renew") else 0]
	var ids: PackedInt32Array = PackedInt32Array()
	for at: int in int(o.n):
		ids.append(world.add_unit(1, type, 10000, 24000 + 1100 * at))
	var squads: PackedInt32Array = PackedInt32Array()
	for at: int in 12:
		var x: int = 20000 + 900 * (at % 3) + rng.next_int(300) - 150
		var y: int = 22650 + 900 * (at / 3) + rng.next_int(300) - 150
		squads.append(world.add_unit(2, Worlds.type_of(world, foe), x, y))
	var sent: Array[Command] = [Command.move(1, ids, 30000, 24000)]
	if o.busy == "1":
		sent.append(Command.attack(2, squads, world.add_building(1, Worlds.type_of(world, "headquarters"), 20, 27)))
	for command: Command in sent:
		command.tick = world.tick
	var crushed: int = 0
	var first: int = 0
	var last: int = 0
	var back: bool = false
	while world.tick < 1200:
		Sim.step(world, sent)
		sent = [] as Array[Command]
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			if world.events[at] == World.Event.CRUSHED:
				crushed += 1
				first = world.tick if first == 0 else first
				last = world.tick
		var going: bool = false
		var alive: PackedInt32Array = PackedInt32Array()
		for id: int in ids:
			if world.index_of(id) >= 0:
				alive.append(id)
				going = going or world.order[world.index_of(id)] != World.Order.IDLE
		if alive.is_empty() or (not going and (o.back == "0" or back)):
			break
		if not going:
			back = true
			var home: Command = Command.move(1, alive, 10000, 24000)
			home.tick = world.tick
			sent = [home]
	var hp: int = 0
	var lost: int = 0
	for id: int in ids:
		var row: int = world.index_of(id)
		hp += world.hp[row] if row >= 0 else 0
		lost += int(row < 0)
	var gone: int = 0
	for id: int in squads:
		gone += int(world.index_of(id) < 0)
	print("D " + JSON.stringify({"arg": arg, "crushed": crushed, "shot": gone - crushed, "first": first, "last": last, "ticks": world.tick, "hp": 100.0 * hp / (ids.size() * world.type_max_hp[type]), "lost": lost, "cost_v": lost * world.type_cost[type], "cost_s": gone * world.type_cost[Worlds.type_of(world, foe)], "reached": int(crushed > 0)}))
