extends RefCounted
## The splash perf arena (plan row ECO1s2p, ADR 0064 sections 1 and 10): 150 rows on a flat open
## map, with the splash switched ON the way ECO1s3 will ship it (`splash_percent` 50, `blast_milli`
## 1000 on the two artillery guns). Built in memory on duplicated defs, so data/*.tres stays as
## shipped and no golden hash moves. Not a test suite.
##
## 16 artillery of player 1 (8 Ironward `artillery` in one column, 8 Facet `renew_artillery` in
## another, 1200 apart) stand 6500 to 8000 milli west of a blob of 134 `dummy` rows of player 2 (a
## heavy tank def with no weapon and 1,000,000 hit points, so no row dies and the scan sees 150
## rows on every tick). The blob is 12 columns of 950 milli with +-50 milli of jitter from a
## DetRandom stream: about formation spacing. Tick 0 orders each gun to attack one blob row of the
## three front columns, level with it (`orders`), so the 16 shells spread over the blob.

const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const RULES_PATH: String = "res://data/dev/arena/rules.tres"
const FOSSIL_PATH: String = "res://data/units/artillery.tres"
const RENEW_PATH: String = "res://data/units/renew_artillery.tres"
const BLOB_PATH: String = "res://data/units/heavy_tank.tres"
const SEED: int = 42
const STREAM_BLOB: int = 7
const COLS: int = 40
const ROWS: int = 30
const GUNS_PER_FACTION: int = 8
const BLOB_UNITS: int = 134
const BLOB_COLUMNS: int = 12
const BLOB_PITCH: int = 950
const JITTER: int = 50
const BLOB_X: int = 22000
const BLOB_Y: int = 9000
const FOSSIL_X: int = 16000
const RENEW_X: int = 14500
const GUN_Y: int = 13750
const GUN_PITCH: int = 1200
const BLOB_HP: int = 1000000
const SHARE_PERCENT: int = 50
const BLAST_MILLI: int = 1000
const TICKS: int = 300
const IMPACT: int = World.Event.IMPACT
const SPLASH_CHECKS: int = World.Stat.SPLASH_CHECKS


## The World with the splash at `share` percent (0 switches it off for the control run) and
## `blast` milli on both guns.
static func build(share: int = SHARE_PERCENT, blast: int = BLAST_MILLI) -> World:
	var fossil: UnitDef = _gun(FOSSIL_PATH, blast)
	var renew: UnitDef = _gun(RENEW_PATH, blast)
	var dummy: UnitDef = (load(BLOB_PATH) as UnitDef).duplicate() as UnitDef
	dummy.type_id = &"dummy"
	dummy.weapon = null
	dummy.requires = null
	dummy.max_hp = BLOB_HP
	var rules: RulesDef = (load(RULES_PATH) as RulesDef).duplicate() as RulesDef
	rules.splash_percent = share
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(COLS, ROWS)
	scenario.player_count = 2
	scenario.rules = rules
	scenario.roster.assign([fossil, renew, dummy])
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	Rig.reveal(world)
	@warning_ignore("integer_division")
	var top: int = GUN_Y - GUN_PITCH * (GUNS_PER_FACTION - 1) / 2
	for k: int in GUNS_PER_FACTION:
		world.add_unit(1, 0, FOSSIL_X, top + k * GUN_PITCH)
		world.add_unit(1, 1, RENEW_X, top + k * GUN_PITCH)
	var rng: DetRandom = DetRandom.create(SEED, STREAM_BLOB)
	for k: int in BLOB_UNITS:
		@warning_ignore("integer_division")
		var line: int = k / BLOB_COLUMNS
		var x: int = (
			BLOB_X + (k % BLOB_COLUMNS) * BLOB_PITCH + rng.next_int(2 * JITTER + 1) - JITTER
		)
		var y: int = BLOB_Y + line * BLOB_PITCH + rng.next_int(2 * JITTER + 1) - JITTER
		world.add_unit(2, 2, x, y)
	return world


## Steps `world` for `ticks` ticks through Sim.step and reads each tick's stats and events. The
## result: `checks` and `impacts` (splash IMPACTs, radius at +7 above 0) and `rows` (unit_count
## after the step; no row dies, so it is the rows the scan saw) for each tick, `overflow`, the
## blob's hit points lost (`blob_lost`), the number of blob rows hurt (`blob_hurt`) and the final
## `hash`.
static func run(world: World, ticks: int = TICKS) -> Dictionary:
	var first: Array[Command] = orders(world)
	var checks: PackedInt32Array = PackedInt32Array()
	var impacts: PackedInt32Array = PackedInt32Array()
	var rows: PackedInt32Array = PackedInt32Array()
	var none: Array[Command] = []
	for _tick: int in ticks:
		Sim.step(world, first if world.tick == 0 else none)
		checks.append(world.stats[SPLASH_CHECKS])
		rows.append(world.unit_count())
		var landed: int = 0
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			if world.events[at] == IMPACT and world.events[at + 7] > 0:
				landed += 1
		impacts.append(landed)
	var lost: int = 0
	var hurt: int = 0
	for row: int in world.hp.size():
		if world.owner[row] == 2:
			lost += BLOB_HP - world.hp[row]
			hurt += 1 if world.hp[row] < BLOB_HP else 0
	return {
		"checks": checks,
		"impacts": impacts,
		"rows": rows,
		"overflow": world.projectile_overflow,
		"blob_lost": lost,
		"blob_hurt": hurt,
		"hash": world.state_hash(),
	}


## The tick 0 orders: gun `i` (player 1, ids 1 to 16) attacks the blob row of the front columns
## that is level with it, a different one for each of the three columns in turn.
static func orders(world: World) -> Array[Command]:
	var found: Array[Command] = []
	var guns: int = 2 * GUNS_PER_FACTION
	for gun: int in guns:
		var id: int = gun + 1
		var y: int = world.pos_y[world.index_of(id)]
		@warning_ignore("integer_division")
		var line: int = clampi((y - BLOB_Y + BLOB_PITCH / 2) / BLOB_PITCH, 0, 10)
		var target: int = guns + 1 + line * BLOB_COLUMNS + (gun % 3)
		var command: Command = Command.attack(1, PackedInt32Array([id]), target)
		command.tick = world.tick
		found.append(command)
	return found


## A duplicate of the unit at `path` whose gun is a duplicate with `blast` milli.
static func _gun(path: String, blast: int) -> UnitDef:
	var def: UnitDef = (load(path) as UnitDef).duplicate() as UnitDef
	def.requires = null
	var weapon: WeaponDef = def.weapon.duplicate() as WeaponDef
	weapon.blast_milli = blast
	def.weapon = weapon
	return def
