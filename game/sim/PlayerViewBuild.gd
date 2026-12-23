class_name PlayerViewBuild
extends RefCounted
## The builder of `PlayerView` (split out of PlayerView.gd at its line cap, sheet row 233, with no
## change of behaviour): `of` copies one player's view of the World into a new view, through the
## `_take_*` slices. `PlayerView.of` calls it. Pure sim: integers only, no Node, no clock, and
## nothing is written to the World.


## The view of `player` on `world` as it stands. One pass over the rows (`_take_rows`) and a few
## slices of the player's own state; nothing is written to the World.
static func of(world: World, player: int) -> PlayerView:
	var view: PlayerView = PlayerView.new()
	view.player = player
	view.tick = world.tick
	view.map_cols = world.map_cols
	view.ore_cells = world.ore_cell.duplicate()
	view.ore_kind = world.ore_kind.duplicate()
	view.ore_mixed = world.ore_mixed
	view._ore_amount = world.ore_amount.duplicate()
	view._ore_most = maxi(world.ore_cell_max, 1)  # As the field art reads it.
	view.map_rows = world.map_rows
	view.map_symmetry = world.map_symmetry
	view.sight_up_tiles = world.sight_up_tiles
	view._input = PlacementInput.copy_of_world(world)
	view._terrain_cost = world.terrain_cost.duplicate()
	_take_tables(view, world)
	_take_player(view, world)
	_take_ghosts(view, world)
	_take_mines(view, world)
	_take_warned(view, world)
	view.reveal_state = world.reveal.duplicate()
	view.playing = Sim.playing(world, player)
	view.upgrades = world.upgrades[player] if player < world.upgrades.size() else 0
	_take_mission(view, world)
	_take_rows(view, world)
	return view


## Copies of the World's type tables and type ids (a dozen entries each, so a caller that writes
## one writes its own), the two rule caps and the weapon tables.
static func _take_tables(view: PlayerView, world: World) -> void:
	view.type_cost = world.type_cost.duplicate()
	view.type_tab = world.type_tab.duplicate()
	view.type_requires = world.type_requires.duplicate()
	view.type_produces = world.type_produces.duplicate()
	view.type_foot_w = world.type_foot_w.duplicate()
	view.type_foot_h = world.type_foot_h.duplicate()
	view.type_speed = world.type_speed.duplicate()
	view.type_weapon = world.type_weapon.duplicate()
	view.type_harvest = world.type_harvest.duplicate()
	view.type_harvest_kind = world.type_harvest_kind.duplicate()
	view.type_power = world.type_power.duplicate()
	view.type_build_ticks = world.type_build_ticks.duplicate()
	view._dock_x = world.type_dock_x.duplicate()
	view._dock_y = world.type_dock_y.duplicate()
	view._type_ids = world.type_ids.duplicate()
	view.type_max_hp = world.type_max_hp.duplicate()
	view.type_armour = world.type_armour.duplicate()
	view.type_sight = world.type_sight.duplicate()
	view.type_faction = world.type_faction.duplicate()
	view.type_strike_kind = world.type_strike_kind.duplicate()
	view.type_radar = world.type_radar.duplicate()
	view.type_strike_radius = world.type_strike_radius.duplicate()
	view.type_charge_ticks = world.type_charge_ticks.duplicate()
	view.type_layer_bit = world.type_layer_bit.duplicate()
	view.weapon_targets = world.weapon_targets.duplicate()
	view.type_repair_classes = world.type_repair_classes.duplicate()
	view.type_repair_slots = world.type_repair_slots.duplicate()
	view.type_pads = world.type_pads.duplicate()
	view.type_upgrade = world.type_upgrade.duplicate()
	view.upgrade_stat = world.upgrade_stat.duplicate()
	view.type_deploys_to = world.type_deploys_to.duplicate()
	view.type_deploy_ticks = world.type_deploy_ticks.duplicate()
	view.upgrade_type_first = world.upgrade_type_first.duplicate()
	view.upgrade_type_count = world.upgrade_type_count.duplicate()
	view.upgrade_types = world.upgrade_types.duplicate()
	view.type_mine_weapon = world.type_mine_weapon.duplicate()
	view.type_mine_cost = world.type_mine_cost.duplicate()
	view.type_move_class = world.type_move_class.duplicate()
	view.mine_cap = world.mine_cap
	view.mine_lay_ticks = world.mine_lay_ticks
	view.sweep_ticks = world.sweep_ticks
	view.sell_refund_percent = world.sell_refund_percent
	view.unit_cap = world.unit_cap
	view.building_cap = world.building_cap
	_take_weapon_tables(view, world)


## `type_range`, `type_min_range` and `type_vs_armour`, read through each type's weapon.
static func _take_weapon_tables(view: PlayerView, world: World) -> void:
	var weapons: PackedInt32Array = world.type_weapon
	var ranges: PackedInt32Array = world.weapon_range
	var min_ranges: PackedInt32Array = world.weapon_min_range
	var percents: PackedInt32Array = world.weapon_vs_armour
	var types: int = weapons.size()
	var made_range: PackedInt32Array = PackedInt32Array()
	var made_min: PackedInt32Array = PackedInt32Array()
	var made_percent: PackedInt32Array = PackedInt32Array()
	made_range.resize(types)
	made_min.resize(types)
	made_percent.resize(types * PlayerView.ARMOUR_CLASSES)
	for type: int in types:
		var weapon: int = weapons[type]
		if weapon < 0 or weapon >= ranges.size():
			continue
		made_range[type] = ranges[weapon]
		if weapon < min_ranges.size():
			made_min[type] = min_ranges[weapon]
		# `_entry` written out: the tables are rebuilt on every view.
		var from: int = weapon * PlayerView.ARMOUR_CLASSES
		var to: int = type * PlayerView.ARMOUR_CLASSES
		for armour: int in mini(PlayerView.ARMOUR_CLASSES, percents.size() - from):
			made_percent[to + armour] = percents[from + armour]
	view.type_range = made_range
	view.type_min_range = made_min
	view.type_vs_armour = made_percent


## The pending ruptures: one entry for each player past 0 whose `strike_tick` is set.
static func _take_warned(view: PlayerView, world: World) -> void:
	var ticks: PackedInt32Array = world.strike_tick
	var xs: PackedInt32Array = world.strike_x
	var ys: PackedInt32Array = world.strike_y
	var players: int = mini(ticks.size(), mini(xs.size(), ys.size()))
	var made_x: PackedInt32Array = PackedInt32Array()
	var made_y: PackedInt32Array = PackedInt32Array()
	var made_tick: PackedInt32Array = PackedInt32Array()
	for who: int in range(1, players):
		if ticks[who] > 0:
			made_x.append(xs[who])
			made_y.append(ys[who])
			made_tick.append(ticks[who])
	view.warned_x = made_x
	view.warned_y = made_y
	view.warned_tick = made_tick


## The player's credits, power and queues. A player past the World's per-player arrays (a hand-built
## World, or the neutral 0 whose entries nothing writes) keeps the empty queues and the zeros.
static func _take_player(view: PlayerView, world: World) -> void:
	view.queue_slots = world.queue_slots
	if view.player < 1 or view.player >= world.credits.size():
		return
	view.credits = world.credits[view.player]
	view.power_made = PlayerView._entry(world.power_made, view.player)
	view.power_used = PlayerView._entry(world.power_used, view.player)
	view.own_strike_tick = PlayerView._entry(world.strike_tick, view.player)
	view.low_power = Power.is_low(world, view.player)
	var first: int = view.player * PlayerView.TABS
	view.queue_count = world.queue_count.slice(first, first + PlayerView.TABS)
	view.queue_progress = world.queue_progress.slice(first, first + PlayerView.TABS)
	view.queue_type = world.queue_type.slice(
		first * view.queue_slots, (first + PlayerView.TABS) * view.queue_slots
	)
	view.rally_x = world.rally_x.slice(first, first + PlayerView.TABS)
	view.rally_y = world.rally_y.slice(first, first + PlayerView.TABS)
	var types: int = world.type_ids.size()
	view._type_ammo = world.type_ammo.duplicate()
	if (view.player + 1) * types <= world.mod_ammo.size():
		view._mod_ammo = world.mod_ammo.slice(view.player * types, (view.player + 1) * types)
	if (view.player + 1) * types <= world.mission_allowed.size():
		view._allowed = world.mission_allowed.slice(view.player * types, (view.player + 1) * types)


## The mission's public state and the player's own group members (see the header); nothing without
## a mission. At most `MissionRulesDef.MEMBERS_MAX` members, kept ascending by id as they come.
static func _take_mission(view: PlayerView, world: World) -> void:
	if world.mission_period == 0:
		return
	view.mission_flags = world.mission_flags.duplicate()
	view.mission_obj_state = world.mission_obj_state.duplicate()
	view.mission_areas = world.mission_areas.duplicate()
	var stride: int = MissionLoad.Group.STRIDE
	var groups: PackedInt32Array = world.mission_groups
	for group: int in world.mission_group_size.size():
		if groups[group * stride + MissionLoad.Group.OWNER] != view.player:
			continue
		var keep: bool = (
			groups[group * stride + MissionLoad.Group.FLAGS] & MissionGroupDef.Flag.AI_KEEP != 0
		)
		var bits: int = PlayerView.MISSION_MEMBER | (PlayerView.MISSION_KEEP if keep else 0)
		var first: int = groups[group * stride + MissionLoad.Group.FIRST]
		for slot: int in range(first, first + world.mission_group_size[group]):
			var id: int = world.mission_member_id[slot]
			if id == 0 or world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
				continue
			# MissionLoad writes each id into one group's stretch only (a spawn, a SPAWN action and a
			# site each fill one group), so an id is inserted once.
			var at: int = view._member_id.bsearch(id)
			view._member_id.insert(at, id)
			view._member_bits.insert(at, bits)
	var site_stride: int = MissionLoad.Site.STRIDE
	for site: int in world.mission_site_freed.size():
		var holding: int = world.mission_sites[site * site_stride + MissionLoad.Site.HOLDING]
		var first_slot: int = groups[holding * stride + MissionLoad.Group.FIRST]
		var at: int = view._member_id.bsearch(world.mission_member_id[first_slot])
		if (
			at < view._member_id.size()
			and view._member_id[at] == world.mission_member_id[first_slot]
		):
			# Only when the holding group is the player's own.
			view._member_bits[at] |= PlayerView.MISSION_HOLDING


## The player's block of the last-seen records, as `ghost_*` copies. A player past the World's
## arrays (the neutral 0, a hand-built World) and a count that the arrays cannot hold keep none.
static func _take_ghosts(view: PlayerView, world: World) -> void:
	var cap: int = world.ghost_cap
	if view.player < 1 or view.player >= world.ghost_count.size() or cap < 1:
		return
	var first: int = view.player * cap
	var count: int = clampi(world.ghost_count[view.player], 0, cap)
	if first + count > world.ghost_id.size():
		return
	view.ghost_count = count
	view.ghost_id = world.ghost_id.slice(first, first + count)
	view.ghost_type = world.ghost_type.slice(first, first + count)
	view.ghost_owner = world.ghost_owner.slice(first, first + count)
	view.ghost_cell = world.ghost_cell.slice(first, first + count)


## The player's own mines and its records of the others', as copies. A player past the World's
## arrays (the neutral 0, a hand-built World) keeps none.
static func _take_mines(view: PlayerView, world: World) -> void:
	var cap: int = world.mine_known_cap
	var owners: PackedInt32Array = world.mine_owner
	var cells: PackedInt32Array = world.mine_cell
	var ids: PackedInt32Array = world.mine_id
	var armed: PackedInt32Array = world.mine_armed_tick
	var made_cell: PackedInt32Array = PackedInt32Array()
	var made_id: PackedInt32Array = PackedInt32Array()
	var made_armed: PackedInt32Array = PackedInt32Array()
	for index: int in mini(world.mine_count, mini(owners.size(), mini(cells.size(), ids.size()))):
		if owners[index] == view.player and index < armed.size():
			made_cell.append(cells[index])
			made_id.append(ids[index])
			made_armed.append(armed[index])
	view.own_mines = made_cell
	view.own_mine_id = made_id
	view.own_mine_armed = made_armed
	if view.player < 1 or view.player >= world.mine_seen_count.size() or cap < 1:
		return
	var first: int = view.player * cap
	var count: int = clampi(world.mine_seen_count[view.player], 0, cap)
	if first + count > world.mine_seen_id.size():
		return
	view.known_mines = world.mine_seen_cell.slice(first, first + count)
	view.known_mine_id = world.mine_seen_id.slice(first, first + count)
	view.known_mine_owner = world.mine_seen_owner.slice(first, first + count)


## The one pass over the rows: copies the columns (one `duplicate()` each), then sorts each row
## into `own_rows`, `seen_rows` or neither, in ascending order, and records which in `_shown`. A
## row of another owner is seen when the visible count of its cell is above 0 in the player's
## block, as `Targeting.sees` says (the rule, inlined over the copied columns); a player the fog
## has no block for sees every row, as there. The lists are built in locals, so that the loop
## reads no member, and stored last.
@warning_ignore("integer_division")
static func _take_rows(view: PlayerView, world: World) -> void:
	view._ids = world.unit_id.duplicate()
	view._owner = world.owner.duplicate()
	view._type = world.type_index.duplicate()
	view._pos_x = world.pos_x.duplicate()
	view._pos_y = world.pos_y.duplicate()
	view._hp = world.hp.duplicate()
	view._build_left = world.build_left.duplicate()
	view._order = world.order.duplicate()
	view._target = world.target.duplicate()
	view._harvest_mode = world.harvest_mode.duplicate()
	view._home = world.home.duplicate()
	view._ammo = world.ammo.duplicate()
	view._ready_tick = world.ready_tick.duplicate()
	view._offline_until = world.offline_until.duplicate()
	view._cargo = world.cargo.duplicate()
	view._carry_mode = world.carry_mode.duplicate()
	view._deploy_cell = world.deploy_cell.duplicate()
	var fog: FogGrid = world.fog
	var cols: int = fog.cols
	var lines: int = fog.rows
	var cells: int = fog.cells
	var visible: PackedInt32Array = fog.visible
	var sees_all: bool = (
		view.player < 1
		or view.player > fog.player_count
		or cols < 1
		or lines < 1
		or cells % cols != 0
		or cells / cols != lines
	)
	var block: int = (view.player - 1) * cells
	var width: int = cols * PlayerView.MILLI_PER_TILE
	var height: int = lines * PlayerView.MILLI_PER_TILE
	var owners: PackedInt32Array = view._owner
	var xs: PackedInt32Array = view._pos_x
	var ys: PackedInt32Array = view._pos_y
	var count: int = view._ids.size()
	var shown: PackedByteArray = PackedByteArray()
	shown.resize(count)
	var stances: PackedInt32Array = world.stance
	var own_stances: PackedInt32Array = PackedInt32Array()
	var own: PackedInt32Array = PackedInt32Array()
	var seen: PackedInt32Array = PackedInt32Array()
	for row: int in count:
		if owners[row] == view.player:
			own.append(row)
			own_stances.append(stances[row])
			shown[row] = PlayerView._OWN
			continue
		var is_seen: bool = sees_all
		if not is_seen:
			var px: int = xs[row]
			var py: int = ys[row]
			if px * 2 > width and px % PlayerView.MILLI_PER_TILE == 0:
				px -= 1
			if py * 2 > height and py % PlayerView.MILLI_PER_TILE == 0:
				py -= 1
			# `clampi` written out: this loop runs once a row of the World, on every think.
			var cell_col: int = px / PlayerView.MILLI_PER_TILE
			if cell_col < 0:
				cell_col = 0
			elif cell_col >= cols:
				cell_col = cols - 1
			var cell_line: int = py / PlayerView.MILLI_PER_TILE
			if cell_line < 0:
				cell_line = 0
			elif cell_line >= lines:
				cell_line = lines - 1
			is_seen = visible[block + cell_line * cols + cell_col] > 0
		if is_seen:
			seen.append(row)
			shown[row] = PlayerView._SEEN
	# Separate copies: a caller's write through columns() must not reach the getters' columns.
	view._public = [
		view._ids.duplicate(),
		view._owner.duplicate(),
		view._type.duplicate(),
		view._pos_x.duplicate(),
		view._pos_y.duplicate(),
		view._hp.duplicate(),
		view._build_left.duplicate(),
	]
	view._shown = shown
	view.own_rows = own
	view.own_stance = own_stances
	view.seen_rows = seen
