extends Node
## TEMPORARY, claude/r279-measure* only: 30 mixed League units on one ATTACK at a factory with defenders (row 279).
## args: key=value joined by commas: seed, from=w|s (where the clump stands).
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const Impls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const ROSTER: Array[String] = ["rifle_squad", "rocket_squad", "light_tank", "heavy_tank", "renew_rifle", "renew_tank", "renew_factory", "renew_defence", "renew_power", "renew_hq", "headquarters", "harvester", "artillery"]
const ARMY: Array[Array] = [["heavy_tank", 4], ["light_tank", 8], ["rocket_squad", 6], ["rifle_squad", 12]]
const CAP: int = 3600


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_play(arg)
	get_tree().quit()


func _add(world: World, owner: int, id: String, x: int, y: int, rng: DetRandom) -> int:
	return world.add_unit(owner, Worlds.type_of(world, id), x + rng.next_int(400) - 200, y + rng.next_int(400) - 200)


func _play(arg: String) -> void:
	var o: Dictionary = {"seed": "2301", "from": "w"}
	for part: String in arg.split(","):
		o[part.get_slice("=", 0)] = part.get_slice("=", 1)
	var rng: DetRandom = DetRandom.create(int(o.seed), 47)
	var world: World = Worlds.open(48, 48, ROSTER as Array[String], "res://data/units/")
	var refused: String = str(Impls.use(world, Impls.Impl.NATIVE))
	if refused != "[]":
		push_error(refused)
		return
	world.add_building(1, Worlds.type_of(world, "headquarters"), 1, 44)
	world.add_building(2, Worlds.type_of(world, "renew_hq"), 44, 1)
	if o.from in ["chase", "rockets", "artillery"]:
		_hunt(world, rng, o.from, arg)
		return
	for line: int in 3:
		world.add_building(2, Worlds.type_of(world, "renew_power"), 44, 6 + 3 * line)
	var goal: int = world.add_building(2, Worlds.type_of(world, "renew_factory"), 28, 23)
	world.add_building(2, Worlds.type_of(world, "renew_defence"), 26, 21)
	world.add_building(2, Worlds.type_of(world, "renew_defence"), 26, 28)
	for at: int in 6:
		_add(world, 2, "renew_rifle", 25500, 22500 + 1000 * at, rng)
	for at: int in 4:
		_add(world, 2, "renew_tank", 26800, 22500 + 1500 * at, rng)
	# The clump: types mixed, 6 deep and 5 wide, its front 9 tiles from the factory.
	var names: Array[String] = []
	for entry: Array in ARMY:
		for _n: int in entry[1]:
			names.append(entry[0])
	for at: int in range(names.size() - 1, 0, -1):
		var other: int = rng.next_int(at + 1)
		var name_at: String = names[at]
		names[at] = names[other]
		names[other] = name_at
	var ids: PackedInt32Array = PackedInt32Array()
	for at: int in names.size():
		var deep: int = 18500 - 900 * (at / 5)
		var wide: int = 22700 + 900 * (at % 5)
		if o.from == "s":
			ids.append(_add(world, 1, names[at], wide + 5000, 24500 + 24500 - deep, rng))
		else:
			ids.append(_add(world, 1, names[at], deep, wide, rng))
	ids.sort()
	var start: Dictionary = {}
	for row: int in world.unit_count():
		start[world.unit_id[row]] = world.hp[row]
	var order: Command = Command.attack(1, ids, goal)
	order.tick = world.tick
	var sent: Array[Command] = [order]
	var fired: Dictionary = {}
	var windows: Array[float] = []
	var window: Dictionary = {}
	var r: Dictionary = {"arg": arg, "kill": 0, "dmg30": 0, "dmgkill": 0, "kills": 0}
	while world.tick < CAP and (world.index_of(goal) >= 0 or world.tick < 450):
		Sim.step(world, sent)
		sent = [] as Array[Command]
		var events: PackedInt32Array = world.events
		for at: int in range(0, events.size(), World.EVENT_STRIDE):
			if events[at] == World.Event.SHOT and ids.has(events[at + 1]):
				fired[events[at + 1]] = true
				window[events[at + 1]] = true
		if world.tick % 45 == 0:
			var alive: int = 0
			var shot: int = 0
			for id: int in ids:
				alive += int(world.index_of(id) >= 0)
				shot += int(world.index_of(id) >= 0 and window.has(id))
			windows.append(100.0 * shot / maxi(alive, 1))
			window = {}
		if r.kill == 0 and world.index_of(goal) < 0:
			r.kill = world.tick
			r.dmgkill = _dealt(world, start, ids)
			r.fired = 100.0 * fired.size() / ids.size()
			r.alive = alive_count(world, ids)
		if world.tick == 450:
			r.alive30 = alive_count(world, ids)
			r.dmg30 = _dealt(world, start, ids)
			r.fired30 = 100.0 * fired.size() / ids.size()
		if alive_count(world, ids) == 0:
			break
	if r.kill == 0:
		r.dmgkill = _dealt(world, start, ids)
		r.fired = 100.0 * fired.size() / ids.size()
		r.alive = alive_count(world, ids)
	for w: int in mini(windows.size(), 10):
		r["w%d" % w] = windows[w]
	print("C " + JSON.stringify(r))


## chase: 6 light tanks after a tanker that flees at 73 with 6 rifle squads around it, all on MOVE (they fire at nothing).
## artillery: 4 rigs at a gun turret with 6 rifle squads in front of it.
## rockets: 8 rocket squads at a heavy tank that stands behind 6 rifle squads, who fire back.
func _hunt(world: World, rng: DetRandom, kind: String, arg: String) -> void:
	var ids: PackedInt32Array = PackedInt32Array()
	var foes: PackedInt32Array = PackedInt32Array()
	var chase: bool = kind == "chase"
	var arty: bool = kind == "artillery"
	for at: int in (6 if chase else 4 if arty else 8):
		ids.append(_add(world, 1, "light_tank" if chase else "artillery" if arty else "rocket_squad", (11000 if chase else 4000 if arty else 8000) - 1000 * (at / 4), 22000 + 1000 * (at % 4), rng))
	var goal: int = world.add_building(2, Worlds.type_of(world, "renew_defence"), 22, 23) if arty else _add(world, 2, "harvester" if chase else "renew_tank", 16000 if chase else 20000, 23500, rng)
	foes.append(goal)
	for at: int in 6:
		foes.append(_add(world, 2, "renew_rifle", (15000 if chase else 18500) + 1000 * (at / 3 if chase else 0), 21500 + 800 * at, rng))
	var hunt: Command = Command.attack(1, ids, goal)
	var sent: Array[Command] = [hunt]
	if chase:
		sent.append(Command.move(2, foes, 44000, 23500))
	for command: Command in sent:
		command.tick = world.tick
	var r: Dictionary = {"arg": arg, "kill": 0, "dmgkill": 0, "alive": 0, "fired": 0.0}
	var first: int = 0
	while world.tick < CAP and world.index_of(goal) >= 0 and alive_count(world, ids) > 0:
		Sim.step(world, sent)
		sent = [] as Array[Command]
		var row: int = world.index_of(goal)
		if first == 0 and row >= 0 and world.hp[row] < world.type_max_hp[world.type_index[row]]:
			first = world.tick
	r.kill = world.tick if world.index_of(goal) < 0 else 0
	r.first = first
	r.alive = alive_count(world, ids)
	r.foes = alive_count(world, foes)
	print("H " + JSON.stringify(r))


func alive_count(world: World, ids: PackedInt32Array) -> int:
	var n: int = 0
	for id: int in ids:
		n += int(world.index_of(id) >= 0)
	return n


func _dealt(world: World, start: Dictionary, ids: PackedInt32Array) -> int:
	var sum: int = 0
	for id: int in start:
		if ids.has(id):
			continue
		var row: int = world.index_of(id)
		sum += int(start[id]) - (maxi(world.hp[row], 0) if row >= 0 else 0)
	return sum
