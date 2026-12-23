class_name MatchSnapshot
extends RefCounted
## The view's copy of one tick (ADR 0012 section 3, plan P38s; v2: ADR 0017 section 6, plan P81).
## capture() fills it from the World: every COPIED array and every ID_LISTS list by duplicate()
## (O(1); the World's next write copies the buffer), the COPIED_SCALARS, the fog by
## FogGrid.copy_into, plus the prev positions the view interpolates from (ADR 0011 section 2). One
## new snapshot per publish: nobody writes a published one, so its arrays may be shared with the
## next snapshot. Pure: no Node, no clock, no engine singleton.
##
## The header order is fixed (ADR 0012 section 3): the creator sets `match_serial` before
## capture(), which compares it with `previous.match_serial`; `last_hash` is set by the creator
## (TickJob, plan P38j) from the loop. capture() sets neither, because the World holds neither.

## The World columns the snapshot carries, under their World names: rows, with the four harvest
## columns; the type and weapon tables the view reads (ADR 0011 section 1, with `type_armour`, ADR
## 0012's amendment), `type_radius` and every Phase 3 type table; the projectile slots it draws;
## the map, with `move_cost` and `terrain_buildable` (the ghost's Placement.reason, ADR 0017 section
## 2) and `ore_cell`; and, from ADR 0017 section 6, every PLAYER_ARRAYS, ORE_ARRAYS and GHOST_ARRAYS
## array and the derived power totals, which ECONOMY has rebuilt by the end of the step.
const COPIED: Array[StringName] = [
	&"unit_id",
	&"owner",
	&"type_index",
	&"pos_x",
	&"pos_y",
	&"order",
	&"hp",
	&"target",
	&"harvest_mode",
	&"cargo",
	&"harvest_slot",
	&"home",
	&"ready_tick",
	&"offline_until",
	&"build_left",
	&"exit_left",
	&"exit_dir",
	&"deploy_cell",
	&"type_deploys_to",
	&"type_deploy_ticks",
	&"type_owned_max",
	&"type_speed",
	&"type_radius",
	&"type_selection_radius",
	&"type_max_hp",
	&"type_armour",
	&"type_weapon",
	&"type_names",
	&"type_foot_w",
	&"type_foot_h",
	&"type_cost",
	&"type_build_ticks",
	&"type_tab",
	&"type_requires",
	&"type_produces",
	&"type_power",
	&"type_harvest",
	&"type_free_unit",
	&"type_dock_x",
	&"type_dock_y",
	&"type_exit_x",
	&"type_exit_y",
	&"type_exit_front",
	&"type_faction",
	&"type_harvest_kind",
	&"type_strike_kind",
	&"type_charge_ticks",
	&"type_strike_radius",
	&"type_radar",
	&"type_layer_bit",
	&"type_pads",
	&"type_repair_classes",
	&"type_upgrade",
	&"upgrades",
	&"weapon_projectile_speed",
	&"weapon_blast_milli",
	&"weapon_targets",
	&"proj_id",
	&"proj_owner",
	&"proj_weapon",
	&"proj_x",
	&"proj_y",
	&"proj_aim_x",
	&"proj_aim_y",
	&"proj_ticks",
	&"terrain",
	&"move_cost",
	&"terrain_buildable",
	&"terrain_cost",
	&"height",
	&"ore_cell",
	&"ore_kind",
	&"credits",
	&"defeated_tick",
	&"had_producer",
	&"stat_built",
	&"stat_lost_units",
	&"stat_lost_buildings",
	&"stat_harvested",
	&"income_percent",
	&"queue_count",
	&"queue_progress",
	&"rally_x",
	&"rally_y",
	&"queue_type",
	&"strike_x",
	&"strike_y",
	&"strike_tick",
	&"ore_amount",
	&"ghost_id",
	&"ghost_type",
	&"ghost_owner",
	&"ghost_cell",
	&"ghost_count",
	&"mine_id",
	&"mine_owner",
	&"mine_cell",
	&"mine_armed_tick",
	&"mine_seen_id",
	&"mine_seen_owner",
	&"mine_seen_cell",
	&"mine_seen_count",
	&"power_made",
	&"power_used",
	&"reveal_site",
	&"reveal",
	&"type_carry_slots",
	&"type_carry_classes",
	&"type_mine_weapon",
	&"type_move_class",
	&"pass_carrier",
	&"ammo",
	&"type_ammo",
	&"mod_ammo",
	&"type_sight",  # The watch rings (P727a): sight is public type data.
	&"stance",  # The command bar's Hold and the chip's shield (P299) read the own units' stance.
	&"mission_areas",
	&"mission_objectives",
	&"mission_obj_state",
	&"mission_obj_progress",
	&"mission_obj_start",
	&"mission_msg_id",
	&"mission_msg_tick",
	&"mission_allowed",
	&"mission_groups",
	&"mission_group_size",
	&"mission_member_id",
	&"mission_obj_list",
	&"mission_member_state",
	&"mission_site_freed",
	&"mission_item_state",
	&"mission_item_x",
	&"mission_item_y",
	&"mission_item_holder",
	&"mission_item_found",
	&"mission_plant_progress",
	&"mission_claim_progress",
	&"mission_sites",
	&"mission_items",
	&"mission_routes",
	&"mission_route_tiles",
	&"mission_route_index",
]
## Every other array of the World's ROW_ARRAYS, TYPE_ARRAYS, WEAPON_ARRAYS, PROJECTILE_ARRAYS,
## MAP_ARRAYS, PLAYER_ARRAYS, ORE_ARRAYS, GHOST_ARRAYS, DERIVED_ARRAYS, SETUP_ARRAYS, PAD_ARRAYS,
## UPGRADE_ARRAYS, PASSENGER_ARRAYS, MINE_ARRAYS, MINE_SEEN_ARRAYS, MISSION_ARRAYS and
## MISSION_DEF_ARRAYS (P705 copies what the HUD, the markers and the build drawer read, see
## `mission_areas`): the sim's working state, which no view reads (P290 copies the mines the
## local player knows). With COPIED it covers those seventeen lists exactly once (a coverage
## test), so a new World array fails until it is classified.
## The air and tech arrays of P232 (ADR 0036 section 3) sit here except `type_layer_bit`,
## `weapon_targets`, `reveal_site`, `reveal`, `type_upgrade`, `upgrades`, `type_pads` and
## `type_repair_classes` (the command bar's Repair, P282) and `type_mine_weapon` (the Mine order,
## P294), which the view and input read (ADR 0036 sections 11 and 14, P248). The derived
## `building_rows` and `harvester_rows` (ADR 0016: row indexes the sim rebuilds when `rows_version`
## moves; a view finds buildings by `type_foot_w` and harvesters by `type_harvest`). The field
## yield's `field_best`, `field_stall` and `field_near` (P697f) are movement's own counts, and so
## are the line-check `stagger` and its per-owner counter `spawned` (row 125).
const NOT_COPIED: Array[StringName] = [
	&"stagger",
	&"spawned",
	&"field_best",
	&"field_stall",
	&"field_near",
	&"type_door_depth",
	&"type_door_depth_e",
	&"carry_mode",
	&"mine_weapon",
	&"mine_at",
	&"type_carry_eject_percent",
	&"type_mine_cost",
	&"type_mine_aware",
	&"type_detect_milli",
	&"type_crush_damage",
	&"type_crushable",
	&"pass_id",
	&"pass_type",
	&"pass_hp",
	&"pass_owner",
	&"type_rearm_ticks",
	&"type_pad_first",
	&"type_repair_hp",
	&"type_repair_period",
	&"type_repair_cost_percent",
	&"type_repair_reach",
	&"type_repair_slots",
	&"type_repair_seek",
	&"pad_offset_x",
	&"pad_offset_y",
	&"upgrade_stat",
	&"upgrade_value",
	&"upgrade_type_first",
	&"upgrade_type_count",
	&"upgrade_types",
	&"goal_x",
	&"goal_y",
	&"group_cell",
	&"order_target",
	&"cooldown",
	&"nav_mode",
	&"field",
	&"nav_cell",
	&"nav_next",
	&"best_dist",
	&"stall",
	&"fog_cell",
	&"type_spacing",
	&"type_acquire",
	&"type_strike_delay",
	&"type_strike_ticks",
	&"type_strike_weapon",
	&"weapon_range",
	&"weapon_min_range",
	&"weapon_damage",
	&"weapon_cooldown",
	&"weapon_vs_armour",
	&"proj_target",
	&"proj_free",
	&"building_rows",
	&"harvester_rows",
	&"air_rows",
	&"repair_rows",
	&"repair_rank",
	&"field_rows",
	&"pad_at",
	&"pad_xy",
	&"air_field",
	&"mod_dealt",
	&"mod_taken",
	&"bonus_credits",
	&"mission_trig_fires",
	&"mission_trig_last",
	&"mission_flags",
	&"mission_triggers",
	&"mission_actions",
	&"mission_spawns",
	&"mission_forbidden",
	&"mission_area_count",
]
## The World ints the snapshot carries besides its header (`mine_cap` is the Mine order's "n/cap"):
## the end of the match (ADR 0018 section 7; 0 while it runs), the two rule ints Placement.reason
## reads (PlacementInput) and the two the construction UI reads (ADR 0026 section 10: the Cancel
## button's refund, the cards' busy state), the unit cap the pill's count reads (P618), and the
## map's symmetry that turns a building's exit and dock for Placement (ADR 0060 section 5). The
## mission's two come first (P705): its check period (0 without a mission) and its local player.
const COPIED_SCALARS: Array[StringName] = [
	&"mission_period",
	&"mission_player",
	&"match_end_tick",
	&"winner",
	&"build_reach_tiles",
	&"building_cap",
	&"unit_cap",
	&"construct_refund_percent",
	&"construction_sites_max",
	&"sell_refund_percent",
	&"pass_count",
	&"mine_count",
	&"mine_known_cap",
	&"mine_cap",
	&"ramp_clearance_tiles",
	&"sight_up_tiles",
	&"ramp_width_min",
	&"ramp_width_max",
	&"ramp_length_max",
	&"ramp_corner_depth_min",
	&"ore_mixed",
	&"ore_cell_max",
	&"map_symmetry",
]
## The World's Array[StringName] id lists, in no World shape list (ADR 0012's amendment). Each is
## copied by duplicate(): a shallow copy of a few immutable StringNames.
const ID_LISTS: Array[StringName] = [&"type_ids", &"weapon_ids", &"terrain_ids", &"faction_ids"]

## Header. `match_serial` and `last_hash` come from the creator; capture() sets the rest.
var match_serial: int = 0
var tick: int = 0
var rows_version: int = 0
var map_version: int = 0
var last_hash: int = 0
## The end of the match (World meanings, ADR 0018 section 7): 0 while it runs, else the tick the
## ending step produced; the winning player, 0 for none yet or a draw. The runner ticks no more
## once a published snapshot shows the end.
var match_end_tick: int = 0
var winner: int = 0
## The refinery rescue (plan row 238, `Rescue`): the seat while `Rescue.open` holds for it, else 0
## (the build panel's refinery price, worked out at capture); what the rescued refinery cost and its
## id (World meanings), which the Sell button's "+N" reads.
var rescue_open: int = 0
var rescue_paid: int = -1
var rescue_id: int = 0

## Rows, unit_count() entries each, ascending by id (World column meanings).
var unit_id: PackedInt32Array = PackedInt32Array()
var owner: PackedInt32Array = PackedInt32Array()
var type_index: PackedInt32Array = PackedInt32Array()
var pos_x: PackedInt32Array = PackedInt32Array()
var pos_y: PackedInt32Array = PackedInt32Array()
var order: PackedInt32Array = PackedInt32Array()
var hp: PackedInt32Array = PackedInt32Array()
var target: PackedInt32Array = PackedInt32Array()
var harvest_mode: PackedInt32Array = PackedInt32Array()
var cargo: PackedInt32Array = PackedInt32Array()
var harvest_slot: PackedInt32Array = PackedInt32Array()
var home: PackedInt32Array = PackedInt32Array()
## The tick a strike building may fire and the tick a blacked-out building comes back (0 = none).
var ready_tick: PackedInt32Array = PackedInt32Array()
var offline_until: PackedInt32Array = PackedInt32Array()
## The construction work left in hundredths of a tick: 0 = complete, above 0 = a site (ADR 0026).
var build_left: PackedInt32Array = PackedInt32Array()
## The drive-out (ADR 0060 section 2): a unit's steps left in its producer's door, a producer's
## gate ticks left (0 = free, a shut door); `exit_dir` the leaving direction while it is above 0.
var exit_left: PackedInt32Array = PackedInt32Array()
var exit_dir: PackedInt32Array = PackedInt32Array()
## The deploy state (ADR 0063 sections 2 and 12): the origin cell + 1 a deploying row heads for or
## sets up on (0 = none), the type a vehicle becomes (-1 = none) and its set-up ticks, for the
## view's marker and progress (`ready_tick` is the set-up's end), and how many of a type a player
## may own, queued ones counted (0 = no limit), for the build drawer's FULL card (P859).
var deploy_cell: PackedInt32Array = PackedInt32Array()
var type_deploys_to: PackedInt32Array = PackedInt32Array()
var type_deploy_ticks: PackedInt32Array = PackedInt32Array()
var type_owned_max: PackedInt32Array = PackedInt32Array()
## The row of `target` in this snapshot, -1 for no target (0) or one that is gone.
var target_row: PackedInt32Array = PackedInt32Array()
## The positions one tick before, aligned to these rows (a new row starts at its position).
var prev_pos_x: PackedInt32Array = PackedInt32Array()
var prev_pos_y: PackedInt32Array = PackedInt32Array()

## The type and weapon tables and the id lists, indexed like the World's.
var type_ids: Array[StringName] = []
var type_speed: PackedInt32Array = PackedInt32Array()
var type_radius: PackedInt32Array = PackedInt32Array()
var type_selection_radius: PackedInt32Array = PackedInt32Array()
var type_max_hp: PackedInt32Array = PackedInt32Array()
var type_armour: PackedInt32Array = PackedInt32Array()
var type_weapon: PackedInt32Array = PackedInt32Array()
var type_names: PackedStringArray = PackedStringArray()
var type_foot_w: PackedInt32Array = PackedInt32Array()
var type_foot_h: PackedInt32Array = PackedInt32Array()
var type_cost: PackedInt32Array = PackedInt32Array()
var type_build_ticks: PackedInt32Array = PackedInt32Array()
var type_tab: PackedInt32Array = PackedInt32Array()
var type_requires: PackedInt32Array = PackedInt32Array()
var type_produces: PackedInt32Array = PackedInt32Array()
var type_power: PackedInt32Array = PackedInt32Array()
var type_harvest: PackedInt32Array = PackedInt32Array()
var type_free_unit: PackedInt32Array = PackedInt32Array()
var type_dock_x: PackedInt32Array = PackedInt32Array()
var type_dock_y: PackedInt32Array = PackedInt32Array()
var type_exit_x: PackedInt32Array = PackedInt32Array()
var type_exit_y: PackedInt32Array = PackedInt32Array()
var type_exit_front: PackedInt32Array = PackedInt32Array()
var type_faction: PackedInt32Array = PackedInt32Array()
var type_harvest_kind: PackedInt32Array = PackedInt32Array()
## What the strike button, its charge ring and its targeting circle read (ADR 0023 section 10).
var type_strike_kind: PackedInt32Array = PackedInt32Array()
var type_charge_ticks: PackedInt32Array = PackedInt32Array()
var type_strike_radius: PackedInt32Array = PackedInt32Array()
## 1 for a radar building (ADR 0047 section 3), else 0.
var type_radar: PackedInt32Array = PackedInt32Array()
## Per player (index 0 unused), derived once per capture by `Radar` with `tick` as the stamp:
## `radar_state` is `Radar.state` (ADR 0062 section 2: 0 ON, 1 NONE, 2 LOW_POWER, 3 BLACKOUT), and
## `radar_dark_until` the stamp a blackout of every radar building ends at (0 for none), which the
## scope's ring drains to whatever the reason. Not World columns, so no coverage list names them
## (ADR 0047 section 3). P842 retired the older `radar_dark` flag.
var radar_dark_until: PackedInt32Array = PackedInt32Array()
var radar_state: PackedInt32Array = PackedInt32Array()
## The layer bit of each type (World.Layer: 1 ground, 2 air, 4 low air) and the layers each weapon
## may hit, for the view and input (ADR 0036 section 5).
var type_layer_bit: PackedInt32Array = PackedInt32Array()
## The pads of each type (an airfield has some) and the move-class mask its repair role serves
## (World.type_repair_classes): the command bar's Repair finds the buildings that serve a unit.
var type_pads: PackedInt32Array = PackedInt32Array()
var type_repair_classes: PackedInt32Array = PackedInt32Array()
## The upgrade a research item gives (-1: not one) and each player's researched upgrades, one bit
## per upgrade: the build drawer's Research tab marks a card whose bit the local player has set
## (P248; it reads only its own entry).
var type_upgrade: PackedInt32Array = PackedInt32Array()
var upgrades: PackedInt32Array = PackedInt32Array()
## Per type, `Upgrades.satellite_mask` (0: no satellite upgrade gates it). Derived at capture, not
## a World column: StrikeAim locks a REVEAL building with `Upgrades.locked(mask, upgrades[player])`.
var type_satellite_mask: PackedInt32Array = PackedInt32Array()
## The carrier tables, the move class and the passenger carrier column (Board and Unload).
var type_carry_slots: PackedInt32Array = PackedInt32Array()
var type_carry_classes: PackedInt32Array = PackedInt32Array()
var type_mine_weapon: PackedInt32Array = PackedInt32Array()  ## The mine weapon index, -1 for none.
var type_move_class: PackedInt32Array = PackedInt32Array()
var pass_carrier: PackedInt32Array = PackedInt32Array()
## Shots left of each row, the shot cap of each type (0: no limit) and the extra cap per player
## and type (`Upgrades`), for a selected aircraft's ammo pips (UF1).
var ammo: PackedInt32Array = PackedInt32Array()
var type_ammo: PackedInt32Array = PackedInt32Array()
var mod_ammo: PackedInt32Array = PackedInt32Array()
## Each row's stance, 1 while it holds position (ADR 0037 section 15): the command bar's Hold and
## the chip's shield read the own units' (P299).
var stance: PackedInt32Array = PackedInt32Array()
## The mission (ADR 0056 section 14, plan P705), copied for the objective card, the markers and the
## result: the area and objective records (MissionLoad.Area and Obj, static for the match), each
## objective's state, progress and start, the message ring (ids and ticks, oldest first) and
## `mission_allowed` (per player and type, 1 open, for the build drawer's LOCKED card, P711). All
## empty, and `mission_allowed` all 1, without a mission. The mechanics (P726) follow the members.
var mission_areas: PackedInt32Array = PackedInt32Array()
var mission_objectives: PackedInt32Array = PackedInt32Array()
var mission_obj_state: PackedInt32Array = PackedInt32Array()
var mission_obj_progress: PackedInt32Array = PackedInt32Array()
## VISIT's areas (P723b): an objective's LIST_FIRST .. + LIST_COUNT entries, for the markers.
var mission_obj_list: PackedInt32Array = PackedInt32Array()
var mission_obj_start: PackedInt32Array = PackedInt32Array()
var mission_msg_id: PackedInt32Array = PackedInt32Array()
var mission_msg_tick: PackedInt32Array = PackedInt32Array()
var mission_allowed: PackedByteArray = PackedByteArray()
## The group records (MissionLoad.Group), the filled size of each group's member stretch and the
## member ids (P711b): a named target's ring finds its rows by these.
var mission_groups: PackedInt32Array = PackedInt32Array()
var mission_group_size: PackedInt32Array = PackedInt32Array()
var mission_member_id: PackedInt32Array = PackedInt32Array()
## Each type's sight (milli-tiles), for the watch rings of an UNSEEN objective (P727a).
var type_sight: PackedInt32Array = PackedInt32Array()
## The mechanics (P726, ADR 0056 sections 6 to 8 and 14), for the markers, the card and the result:
## each member's MissionGroupDef.MemberState; the captive sites' records (MissionLoad.Site) and
## freed ticks; the items' records (MissionLoad.Item) and state, x, y, holder and found bits; the
## plant and claim counts. The fog holds here too: an item the mission's player has not found is
## copied masked (state -1, x, y and holder 0, and its record's cell 0), every item's found bits
## are only that player's (an ITEM event's too), and `mission_site_holding` names a
## site's holding building only while that player sees a cell of it or keeps its last-seen record
## (0 otherwise). `mission_member_id` still holds every member's id, the holding building's too, on
## purpose: the view gates on fog there, as the target ring does.
var mission_member_state: PackedInt32Array = PackedInt32Array()
var mission_sites: PackedInt32Array = PackedInt32Array()
var mission_site_freed: PackedInt32Array = PackedInt32Array()
var mission_site_holding: PackedInt32Array = PackedInt32Array()
var mission_items: PackedInt32Array = PackedInt32Array()
var mission_item_state: PackedInt32Array = PackedInt32Array()
var mission_item_x: PackedInt32Array = PackedInt32Array()
var mission_item_y: PackedInt32Array = PackedInt32Array()
var mission_item_holder: PackedInt32Array = PackedInt32Array()
var mission_item_found: PackedInt32Array = PackedInt32Array()
var mission_plant_progress: PackedInt32Array = PackedInt32Array()
var mission_claim_progress: PackedInt32Array = PackedInt32Array()
## The convoys (P725): the route records (MissionLoad.Route), their waypoint tiles (x, y pairs) and
## each route's index (MissionRoutes); `mission_locked_ids`, ascending, the ids of the living LOCKED
## members, which the view never selects.
var mission_routes: PackedInt32Array = PackedInt32Array()
var mission_route_tiles: PackedInt32Array = PackedInt32Array()
var mission_route_index: PackedInt32Array = PackedInt32Array()
var mission_locked_ids: PackedInt32Array = PackedInt32Array()
## Per captive site, its captives still to bring out (LIVE and alive, aboard included; P727a's
## flare): the player's own people, so no fog applies. Snapshot only.
var mission_site_left: PackedInt32Array = PackedInt32Array()
## The mission's check period (0: no mission) and its local player.
var mission_period: int = 0
var mission_player: int = 0
var weapon_targets: PackedInt32Array = PackedInt32Array()
var weapon_ids: Array[StringName] = []
var faction_ids: Array[StringName] = []
var weapon_projectile_speed: PackedInt32Array = PackedInt32Array()
## The blast radius of each weapon, milli-tiles (a mine weapon's blast, a shell gun's splash; 0 for
## the others): the blast fx.
var weapon_blast_milli: PackedInt32Array = PackedInt32Array()

## Projectile slots (proj_id 0 = free) and the previous snapshot's slots. A slot whose `proj_id`
## differs from `prev_proj_id` is new in this tick.
var proj_id: PackedInt32Array = PackedInt32Array()
var proj_owner: PackedInt32Array = PackedInt32Array()
var proj_weapon: PackedInt32Array = PackedInt32Array()
var proj_x: PackedInt32Array = PackedInt32Array()
var proj_y: PackedInt32Array = PackedInt32Array()
## Where a slot's shot lands (milli-tiles) and the ticks it still flies, 1 in its last tick: the
## sim's own columns (Combat), copied for the view's climb and arc (plan P885, ADR 0012 addendum
## 2026-12-01). A free slot keeps its last values; read them only where `proj_id` is not 0.
var proj_aim_x: PackedInt32Array = PackedInt32Array()
var proj_aim_y: PackedInt32Array = PackedInt32Array()
var proj_ticks: PackedInt32Array = PackedInt32Array()
var prev_proj_id: PackedInt32Array = PackedInt32Array()
var prev_proj_x: PackedInt32Array = PackedInt32Array()
var prev_proj_y: PackedInt32Array = PackedInt32Array()

## The map: 0 x 0 with no map. `terrain` holds an index into `terrain_ids` per cell; the move
## cost per class and cell (0 under a building), the buildable flag per terrain index and the ore
## cells, ascending.
var map_cols: int = 0
var map_rows: int = 0
## The map's symmetry (`World.map_symmetry`, static map data): Placement turns each building's exit
## and dock by its facing, which reads it (ADR 0060 section 5).
var map_symmetry: int = 0
var terrain: PackedByteArray = PackedByteArray()
var terrain_ids: Array[StringName] = []
var move_cost: PackedByteArray = PackedByteArray()
var terrain_buildable: PackedByteArray = PackedByteArray()
## The move cost per terrain kind and class (`World.terrain_cost`, static per match): the deploy
## ghost's known ground, which must not read `move_cost` under an unseen building (P861).
var terrain_cost: PackedByteArray = PackedByteArray()
## The height level per cell (ADR 0055 section 1; `MapRelief.LOW` to `CLIFF`), static per match.
var height: PackedByteArray = PackedByteArray()
var ore_cell: PackedInt32Array = PackedInt32Array()
## The `World.HarvestKind` of each `ore_cell` entry, and whether the match mixes two (ADR 0061
## section 2; with `ore_mixed` 0 every cell holds the one kind). Static per match.
var ore_kind: PackedByteArray = PackedByteArray()
var ore_mixed: int = 0
## The ore a cell holds at most (the World's effective value, ADR 0061 section 5), for the stages.
var ore_cell_max: int = 0
## An independent copy of the World's fog; it answers every FogGrid read method.
var fog: FogGrid = FogGrid.new()

## The players (World layouts, ADR 0017 section 3): per player, index 0 neutral; per player and
## tab, `player * World.TABS + tab`; per queue slot, `(player * World.TABS + tab) * queue_slots +
## slot`. Then the ore left per `ore_cell` entry, the last-seen records (`player * ghost_cap + i`,
## live below `ghost_count[player]`) and the power totals per player.
var credits: PackedInt32Array = PackedInt32Array()
var defeated_tick: PackedInt32Array = PackedInt32Array()
var had_producer: PackedInt32Array = PackedInt32Array()
var stat_built: PackedInt32Array = PackedInt32Array()
var stat_lost_units: PackedInt32Array = PackedInt32Array()
var stat_lost_buildings: PackedInt32Array = PackedInt32Array()
var stat_harvested: PackedInt32Array = PackedInt32Array()
var income_percent: PackedInt32Array = PackedInt32Array()
var queue_count: PackedInt32Array = PackedInt32Array()
var queue_progress: PackedInt32Array = PackedInt32Array()
var rally_x: PackedInt32Array = PackedInt32Array()
var rally_y: PackedInt32Array = PackedInt32Array()
var queue_type: PackedInt32Array = PackedInt32Array()
## The pending rupture per player, 0 = none: its point and the tick it lands (the warning marker).
var strike_x: PackedInt32Array = PackedInt32Array()
var strike_y: PackedInt32Array = PackedInt32Array()
var strike_tick: PackedInt32Array = PackedInt32Array()
var ore_amount: PackedInt32Array = PackedInt32Array()
var ghost_id: PackedInt32Array = PackedInt32Array()
var ghost_type: PackedInt32Array = PackedInt32Array()
var ghost_owner: PackedInt32Array = PackedInt32Array()
var ghost_cell: PackedInt32Array = PackedInt32Array()
var ghost_count: PackedInt32Array = PackedInt32Array()
## The mines (ADR 0037 section 8; World layouts): the laid table, `mine_count` live entries, and the
## records, `player * mine_known_cap + i` live below `mine_seen_count[player]`. The view draws the
## local player's own (owner is the player) and its records only, and never an unknown enemy mine.
var mine_count: int = 0
var mine_known_cap: int = 0
var mine_cap: int = 0  ## The most mines a player may have laid (the Mine button's "n/cap").
var mine_id: PackedInt32Array = PackedInt32Array()
var mine_owner: PackedInt32Array = PackedInt32Array()
var mine_cell: PackedInt32Array = PackedInt32Array()
var mine_armed_tick: PackedInt32Array = PackedInt32Array()
var mine_seen_id: PackedInt32Array = PackedInt32Array()
var mine_seen_owner: PackedInt32Array = PackedInt32Array()
var mine_seen_cell: PackedInt32Array = PackedInt32Array()
var mine_seen_count: PackedInt32Array = PackedInt32Array()
var power_made: PackedInt32Array = PackedInt32Array()
var power_used: PackedInt32Array = PackedInt32Array()
## The satellite sweep (ADR 0036 section 11), per player: the space centre that fired it (0 none)
## and the state (0 off, 1 on, 2 paused). The enemy's badge reads `reveal`, the owner's strike
## button `reveal_site`; the view reads only the local player's `reveal_site` and never resolves
## another player's site to a row (fog fairness).
var reveal_site: PackedInt32Array = PackedInt32Array()
var reveal: PackedInt32Array = PackedInt32Array()
## The rule ints Placement.reason reads (RulesDef).
var build_reach_tiles: int = 0
var building_cap: int = 0
var unit_cap: int = 0  ## The most mobile rows a player may have: the pill's count "n/cap" (P618).
## The ramp rule ints (ADR 0055 section 6, RulesDef): the clearance the ghost marks, the widths and
## the length a ramp has.
var ramp_clearance_tiles: int = 0
## How far a ground unit on low ground sees up (RulesDef.sight_up_tiles, ADR 0055 section 4).
var sight_up_tiles: int = 0
var ramp_width_min: int = 0
var ramp_width_max: int = 0
var ramp_length_max: int = 0
var ramp_corner_depth_min: int = 0
## The rule ints the construction UI reads (RulesDef): the refund share of a cancel, in percent, and
## how many sites a player builds at once.
var construct_refund_percent: int = 0
var construction_sites_max: int = 0
## The share of its price a sale pays at full health (ADR 0037 section 3): the Sell "+N" label.
var sell_refund_percent: int = 0
var pass_count: int = 0  ## Squads aboard a carrier: the live records of `pass_carrier`.

## This tick's events (World.EVENT_STRIDE ints each) and work counts (World.Stat).
var events: PackedInt32Array = PackedInt32Array()
var stats: PackedInt32Array = PackedInt32Array()

## Timings in microseconds, set by the tick job (plan P38j): the probe's per-phase split (empty
## without a probe), Sim.step, the whole job, its post and its end, and the computer players'
## thinks (`think_usec`, ADR 0030 section 4: the time of the batch this tick collected, 0 on a tick
## that collects none, ADR 0038 section 7).
var phase_usec: PackedInt64Array = PackedInt64Array()
## The ECONOMY sub-steps and the INTENTS line checks of the same probe (P893d, report-only).
var part_usec: PackedInt64Array = PackedInt64Array()
var step_usec: int = 0
var job_usec: int = 0
var think_usec: int = 0
## The time the job blocked on the AI thread's batch in this tick's step 1 (ADR 0038 section 7);
## 0 when it was ready, when none was in flight, and always in SYNC.
var ai_wait_usec: int = 0
## The time the job spent freeing the snapshot the runner handed it at its start (row 211 PR 4,
## report-only): outside `job_usec` (the clock starts after it) but inside the latency from post to
## done, so a rise in late or held ticks can be read against it. -1 when it freed none (SYNC, the
## first job after a start).
var discard_usec: int = -1
var post_usec: int = 0
var end_usec: int = 0


func unit_count() -> int:
	return unit_id.size()


## The row of unit `id` (binary search over the ascending ids), or -1 when it is not here.
func index_of(id: int) -> int:
	var ids: PackedInt32Array = unit_id
	var at: int = ids.bsearch(id)
	if at < ids.size() and ids[at] == id:
		return at
	return -1


## The cell of the point (x, y) in milli-tiles, by World.cell_of's formula (ADR 0033): a point on a
## tile border past the middle of the map is in the tile before it (`FixedMath.centre_side`), as
## `Targeting.sees` reads it. Clamped into the map, so a point outside it gives the nearest edge
## cell; 0 with no map. LastSeen's ghost cell is a floor and is not this.
@warning_ignore("integer_division")
func cell_of(x: int, y: int) -> int:
	if map_cols == 0:
		return 0
	var column: int = clampi(
		FixedMath.centre_side(x, map_cols * World.MILLI_PER_TILE) / World.MILLI_PER_TILE,
		0,
		map_cols - 1
	)
	var row: int = clampi(
		FixedMath.centre_side(y, map_rows * World.MILLI_PER_TILE) / World.MILLI_PER_TILE,
		0,
		map_rows - 1
	)
	return row * map_cols + column


## The input Placement.reason reads, over this snapshot's arrays (ADR 0017 section 2): the view
## judges a ghost with the code the sim runs on PlacementInput.of_world. Its arrays are this
## snapshot's, which nobody writes after the publish, so it answers as the World did at this tick.
func placement_input() -> PlacementInput:
	var input: PlacementInput = PlacementInput.new()
	input.map_cols = map_cols
	input.map_rows = map_rows
	input.terrain = terrain
	input.terrain_buildable = terrain_buildable
	input.height = height
	input.ramp_clearance_tiles = ramp_clearance_tiles
	input.move_cost = move_cost
	input.explored = fog.explored
	input.fog_cells = fog.cells
	input.fog_player_count = fog.player_count
	input.owner = owner
	input.type_index = type_index
	input.pos_x = pos_x
	input.pos_y = pos_y
	input.deploy_cell = deploy_cell
	input.ready_tick = ready_tick
	input.type_speed = type_speed
	input.type_radius = type_radius
	input.type_foot_w = type_foot_w
	input.type_foot_h = type_foot_h
	input.type_exit_x = type_exit_x
	input.type_exit_y = type_exit_y
	input.type_exit_front = type_exit_front
	input.type_dock_x = type_dock_x
	input.type_dock_y = type_dock_y
	input.map_symmetry = map_symmetry
	input.build_reach_tiles = build_reach_tiles
	input.building_cap = building_cap
	return input


## How many mines `player` has laid, with no allocation (the Mine button's "n").
func own_mine_count(player: int) -> int:
	var count: int = 0
	var live: int = mini(mine_count, mine_owner.size())
	for index: int in live:
		if mine_owner[index] == player:
			count += 1
	return count


## The mines `player` may draw (ADR 0037 section 8; the one reader of the mine columns): its own
## (`own_cell`, `own_armed`, the tick each arms, ascending mine id) and the ones it found
## (`known_cell`, `known_owner`, the order of its records). A mine it has not found is in neither.
func mines_for(player: int) -> Dictionary:
	var own_cell: PackedInt32Array = PackedInt32Array()
	var own_armed: PackedInt32Array = PackedInt32Array()
	var known_cell: PackedInt32Array = PackedInt32Array()
	var known_owner: PackedInt32Array = PackedInt32Array()
	var live: int = mini(
		mine_count, mini(mine_owner.size(), mini(mine_cell.size(), mine_armed_tick.size()))
	)
	for index: int in live:
		if mine_owner[index] == player:
			own_cell.append(mine_cell[index])
			own_armed.append(mine_armed_tick[index])
	if player >= 1 and player < mine_seen_count.size() and mine_known_cap >= 1:
		var first: int = player * mine_known_cap
		var count: int = clampi(mine_seen_count[player], 0, mine_known_cap)
		if first + count <= mini(mine_seen_cell.size(), mine_seen_owner.size()):
			known_cell = mine_seen_cell.slice(first, first + count)
			known_owner = mine_seen_owner.slice(first, first + count)
	return {
		&"own_cell": own_cell,
		&"own_armed": own_armed,
		&"known_cell": known_cell,
		&"known_owner": known_owner,
	}


## Copies the World's tick into this snapshot, whose `match_serial` the caller has set. `previous`
## is the last published snapshot, or null: when it is null or of another match, prev = current,
## as copies (O(1)), so a test that writes this snapshot's pos_* or proj_* to set up a view case
## (ADR 0012 section 3) leaves its prev_* alone. Otherwise prev_proj_* are its proj_*, and
## prev_pos_* are its pos_* while the rows are the same (`rows_version` unchanged, no copy), else
## aligned by id.
func capture(world: World, previous: MatchSnapshot) -> void:
	tick = world.tick
	rows_version = world.rows_version
	map_version = world.map_version
	map_cols = world.map_cols
	map_rows = world.map_rows
	map_symmetry = world.map_symmetry
	match_end_tick = world.match_end_tick
	mission_period = world.mission_period
	mission_player = world.mission_player
	winner = world.winner
	rescue_open = world.rescue_seat if Rescue.open(world, world.rescue_seat) else 0
	rescue_paid = world.rescue_paid
	rescue_id = world.rescue_id
	build_reach_tiles = world.build_reach_tiles
	building_cap = world.building_cap
	unit_cap = world.unit_cap
	ramp_clearance_tiles = world.ramp_clearance_tiles
	sight_up_tiles = world.sight_up_tiles
	ramp_width_min = world.ramp_width_min
	ramp_width_max = world.ramp_width_max
	ramp_length_max = world.ramp_length_max
	ramp_corner_depth_min = world.ramp_corner_depth_min
	construct_refund_percent = world.construct_refund_percent
	construction_sites_max = world.construction_sites_max
	sell_refund_percent = world.sell_refund_percent
	pass_count = world.pass_count
	mine_count = world.mine_count
	mine_known_cap = world.mine_known_cap
	mine_cap = world.mine_cap
	ore_mixed = world.ore_mixed
	ore_cell_max = world.ore_cell_max
	unit_id = world.unit_id.duplicate()
	owner = world.owner.duplicate()
	type_index = world.type_index.duplicate()
	pos_x = world.pos_x.duplicate()
	pos_y = world.pos_y.duplicate()
	order = world.order.duplicate()
	hp = world.hp.duplicate()
	target = world.target.duplicate()
	harvest_mode = world.harvest_mode.duplicate()
	cargo = world.cargo.duplicate()
	harvest_slot = world.harvest_slot.duplicate()
	home = world.home.duplicate()
	ready_tick = world.ready_tick.duplicate()
	offline_until = world.offline_until.duplicate()
	build_left = world.build_left.duplicate()
	exit_left = world.exit_left.duplicate()
	exit_dir = world.exit_dir.duplicate()
	deploy_cell = world.deploy_cell.duplicate()
	type_deploys_to = world.type_deploys_to.duplicate()
	type_deploy_ticks = world.type_deploy_ticks.duplicate()
	type_owned_max = world.type_owned_max.duplicate()
	type_speed = world.type_speed.duplicate()
	type_radius = world.type_radius.duplicate()
	type_selection_radius = world.type_selection_radius.duplicate()
	type_max_hp = world.type_max_hp.duplicate()
	type_armour = world.type_armour.duplicate()
	type_weapon = world.type_weapon.duplicate()
	type_names = world.type_names.duplicate()
	type_foot_w = world.type_foot_w.duplicate()
	type_foot_h = world.type_foot_h.duplicate()
	type_cost = world.type_cost.duplicate()
	type_build_ticks = world.type_build_ticks.duplicate()
	type_tab = world.type_tab.duplicate()
	type_requires = world.type_requires.duplicate()
	type_produces = world.type_produces.duplicate()
	type_power = world.type_power.duplicate()
	type_harvest = world.type_harvest.duplicate()
	type_free_unit = world.type_free_unit.duplicate()
	type_dock_x = world.type_dock_x.duplicate()
	type_dock_y = world.type_dock_y.duplicate()
	type_exit_x = world.type_exit_x.duplicate()
	type_exit_y = world.type_exit_y.duplicate()
	type_exit_front = world.type_exit_front.duplicate()
	type_faction = world.type_faction.duplicate()
	type_harvest_kind = world.type_harvest_kind.duplicate()
	type_strike_kind = world.type_strike_kind.duplicate()
	type_charge_ticks = world.type_charge_ticks.duplicate()
	type_strike_radius = world.type_strike_radius.duplicate()
	type_radar = world.type_radar.duplicate()
	type_layer_bit = world.type_layer_bit.duplicate()
	type_pads = world.type_pads.duplicate()
	type_repair_classes = world.type_repair_classes.duplicate()
	type_upgrade = world.type_upgrade.duplicate()
	upgrades = world.upgrades.duplicate()
	type_carry_slots = world.type_carry_slots.duplicate()
	type_mine_weapon = world.type_mine_weapon.duplicate()
	type_carry_classes = world.type_carry_classes.duplicate()
	type_move_class = world.type_move_class.duplicate()
	pass_carrier = world.pass_carrier.duplicate()
	ammo = world.ammo.duplicate()
	stance = world.stance.duplicate()
	type_ammo = world.type_ammo.duplicate()
	mod_ammo = world.mod_ammo.duplicate()
	mission_areas = world.mission_areas.duplicate()
	mission_objectives = world.mission_objectives.duplicate()
	mission_obj_state = world.mission_obj_state.duplicate()
	mission_obj_progress = world.mission_obj_progress.duplicate()
	mission_obj_start = world.mission_obj_start.duplicate()
	mission_msg_id = world.mission_msg_id.duplicate()
	mission_msg_tick = world.mission_msg_tick.duplicate()
	mission_allowed = world.mission_allowed.duplicate()
	mission_groups = world.mission_groups.duplicate()
	mission_group_size = world.mission_group_size.duplicate()
	mission_member_id = world.mission_member_id.duplicate()
	type_sight = world.type_sight.duplicate()
	mission_obj_list = world.mission_obj_list.duplicate()
	MissionCapture.mechanics(self, world)
	weapon_targets = world.weapon_targets.duplicate()
	weapon_projectile_speed = world.weapon_projectile_speed.duplicate()
	weapon_blast_milli = world.weapon_blast_milli.duplicate()
	proj_id = world.proj_id.duplicate()
	proj_owner = world.proj_owner.duplicate()
	proj_weapon = world.proj_weapon.duplicate()
	proj_x = world.proj_x.duplicate()
	proj_y = world.proj_y.duplicate()
	proj_aim_x = world.proj_aim_x.duplicate()
	proj_aim_y = world.proj_aim_y.duplicate()
	proj_ticks = world.proj_ticks.duplicate()
	terrain = world.terrain.duplicate()
	move_cost = world.move_cost.duplicate()
	terrain_buildable = world.terrain_buildable.duplicate()
	terrain_cost = world.terrain_cost.duplicate()
	height = world.height.duplicate()
	ore_cell = world.ore_cell.duplicate()
	ore_kind = world.ore_kind.duplicate()
	_capture_players(world)
	_capture_radar(world)
	_capture_satellite(world)
	type_ids = world.type_ids.duplicate()
	faction_ids = world.faction_ids.duplicate()
	weapon_ids = world.weapon_ids.duplicate()
	terrain_ids = world.terrain_ids.duplicate()
	events = world.events.duplicate()
	MissionCapture.item_events(self, world)
	stats = world.stats.duplicate()
	world.fog.copy_into(fog)
	MissionCapture.holding(self, world)
	_fill_target_rows()
	if previous == null or previous.match_serial != match_serial:
		prev_pos_x = pos_x.duplicate()
		prev_pos_y = pos_y.duplicate()
		prev_proj_id = proj_id.duplicate()
		prev_proj_x = proj_x.duplicate()
		prev_proj_y = proj_y.duplicate()
		return
	prev_proj_id = previous.proj_id
	prev_proj_x = previous.proj_x
	prev_proj_y = previous.proj_y
	if previous.rows_version == rows_version:
		prev_pos_x = previous.pos_x
		prev_pos_y = previous.pos_y
	else:
		_align_prev(previous.unit_id, previous.pos_x, previous.pos_y)


## `radar_dark_until` and `radar_state` for players 1 to `player_count`, stamped with `tick`. The
## two arrays are sized on the first capture and then only written in place.
func _capture_radar(world: World) -> void:
	var size: int = world.player_count + 1
	if radar_state.size() != size:
		radar_dark_until.resize(size)
		radar_state.resize(size)
	for player: int in range(1, size):
		radar_dark_until[player] = Radar.dark_until(world, player, tick)
		radar_state[player] = Radar.state(world, player, tick)


## `type_satellite_mask` for every type, sized on the first capture and then written in place.
func _capture_satellite(world: World) -> void:
	var types: int = world.type_ids.size()
	if type_satellite_mask.size() != types:
		type_satellite_mask.resize(types)
	for type: int in types:
		type_satellite_mask[type] = Upgrades.satellite_mask(
			world.upgrade_stat,
			world.upgrade_type_first,
			world.upgrade_type_count,
			world.upgrade_types,
			type
		)


## The player, ore and ghost arrays and the power totals (ADR 0017 section 6), by duplicate().
func _capture_players(world: World) -> void:
	credits = world.credits.duplicate()
	defeated_tick = world.defeated_tick.duplicate()
	had_producer = world.had_producer.duplicate()
	stat_built = world.stat_built.duplicate()
	stat_lost_units = world.stat_lost_units.duplicate()
	stat_lost_buildings = world.stat_lost_buildings.duplicate()
	stat_harvested = world.stat_harvested.duplicate()
	income_percent = world.income_percent.duplicate()
	queue_count = world.queue_count.duplicate()
	queue_progress = world.queue_progress.duplicate()
	rally_x = world.rally_x.duplicate()
	rally_y = world.rally_y.duplicate()
	queue_type = world.queue_type.duplicate()
	strike_x = world.strike_x.duplicate()
	strike_y = world.strike_y.duplicate()
	strike_tick = world.strike_tick.duplicate()
	ore_amount = world.ore_amount.duplicate()
	ghost_id = world.ghost_id.duplicate()
	ghost_type = world.ghost_type.duplicate()
	ghost_owner = world.ghost_owner.duplicate()
	ghost_cell = world.ghost_cell.duplicate()
	ghost_count = world.ghost_count.duplicate()
	mine_id = world.mine_id.duplicate()
	mine_owner = world.mine_owner.duplicate()
	mine_cell = world.mine_cell.duplicate()
	mine_armed_tick = world.mine_armed_tick.duplicate()
	mine_seen_id = world.mine_seen_id.duplicate()
	mine_seen_owner = world.mine_seen_owner.duplicate()
	mine_seen_cell = world.mine_seen_cell.duplicate()
	mine_seen_count = world.mine_seen_count.duplicate()
	power_made = world.power_made.duplicate()
	power_used = world.power_used.duplicate()
	reveal_site = world.reveal_site.duplicate()
	reveal = world.reveal.duplicate()


## target_row in one walk over the rows: each target id found by binary search over the ascending
## ids, -1 for an id that is not here. Ids start at 1, so a target of 0 (none) is never found.
func _fill_target_rows() -> void:
	var ids: PackedInt32Array = unit_id
	var targets: PackedInt32Array = target
	var count: int = ids.size()
	var rows: PackedInt32Array = PackedInt32Array()
	rows.resize(count)
	for row: int in count:
		var id: int = targets[row]
		var at: int = ids.bsearch(id)
		rows[row] = at if at < count and ids[at] == id else -1
	target_row = rows


## The merge walk of ADR 0011 section 2 over two ascending id lists: a row whose id was in the
## previous snapshot keeps that position as its prev, a new row starts at its position, and the
## previous rows that are gone are skipped.
func _align_prev(
	old_ids: PackedInt32Array, old_x: PackedInt32Array, old_y: PackedInt32Array
) -> void:
	var ids: PackedInt32Array = unit_id
	var xs: PackedInt32Array = pos_x
	var ys: PackedInt32Array = pos_y
	var count: int = ids.size()
	var old_count: int = old_ids.size()
	var out_x: PackedInt32Array = PackedInt32Array()
	var out_y: PackedInt32Array = PackedInt32Array()
	out_x.resize(count)
	out_y.resize(count)
	var old: int = 0
	for row: int in count:
		var id: int = ids[row]
		while old < old_count and old_ids[old] < id:
			old += 1
		if old < old_count and old_ids[old] == id:
			out_x[row] = old_x[old]
			out_y[row] = old_y[old]
		else:
			out_x[row] = xs[row]
			out_y[row] = ys[row]
	prev_pos_x = out_x
	prev_pos_y = out_y
