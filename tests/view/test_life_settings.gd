extends GdUnitTestSuite
## The numbers of the unit life (plan P136, ADR 0027 section 8): `LifeSettings` holds the field of
## every core row (P136 to P145) with its default, `data/life_settings.tres` writes every default
## out, every life consumer falls back to that file when its `life` is unset and keeps one it is
## given, every weapon that a turreted vehicle or a defence fires has a recoil row, and the
## simulation never loads the file (view only, not in `defs_hash`).

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const PATH: String = "res://data/life_settings.tres"
const UNITS_DIR: String = "res://data/units/"
## Every field of the core rows with its default, typed again here so a changed default or a lost
## field fails. The dictionaries are listed below, apart.
const SCALARS: Dictionary[StringName, Variant] = {
	&"reduced": false,
	&"recoil_out_ms": 50,
	&"recoil_back_ms": 200,
	&"kick_slots": 128,
	&"drive_shake_px": 0.5,
	&"drive_shake_ms": 80,
	&"look_every_ms": 6000,
	&"look_every_spread_ms": 4000,
	&"look_ms": 900,
	&"sweep_frames": 2,
	&"sweep_ms": 700,
	&"idle_after_ms": 1500,
	&"idle_every_ms": 4000,
	&"idle_every_spread_ms": 3000,
	&"idle_ms": 600,
	&"dust_every_milli": 700,
	&"dust_life_ms": 600,
	&"dust_slots": 48,
	&"launch_ms": 700,
	&"fall_ms": 600,
	&"net_land_ms": 600,
	&"strike_slots": 8,
	&"reveal_fade_ms": 600,
	&"reveal_warn_ms": 5000,
	&"low_power_rate": 0.5,
	&"emit_rise_px": 24.0,
	&"emit_drift_px": 6.0,
	&"emitter_slots": 80,
	&"dust_back_milli": 300,
	&"dust_alpha": 0.8,
	&"dust_grow_from": 0.6,
	&"dust_grow_to": 1.2,
	&"strike_rise_px": 96.0,
	&"launch_flash_ms": 250,
	&"fall_shadow_from": 0.4,
	&"fall_shadow_alpha": 0.5,
	&"net_scale_from": 1.6,
	&"net_alpha": 0.9,
	&"net_settle_ms": 500,
	&"launch_ring_grow_to": 2.0,
	&"emit_alpha": 0.85,
	&"emit_grow_from": 0.6,
	&"emit_grow_to": 1.2,
	&"emit_flame_from": 1.0,
	&"emit_flame_to": 0.7,
	&"damage_writes_per_frame": 60,  # P159: the two stage lists are in test_building_damage.gd.
	&"damage_building_writes": 20,
	&"damage_loose": true,  # P161
	&"damage_slots": 80,  # P148: the damage particles (lists: DAMAGE_EMIT_MS and DAMAGE_LIFE_MS).
	&"damage_smoke_cap": 30,
	&"damage_fire_scale": 1.6,
	&"damage_vehicle_fire_scale": 0.8,
	&"damage_rise_px": 28.0,
	&"damage_smoke_rise_px": 64.0,  # P891: a building's smoke and soot lift off the roof.
	&"damage_smoke_alpha": 0.6,
	&"damage_spark_rise_px": 14.0,
	&"glow_weak_alpha": 0.3,
	&"glow_strong_alpha": 0.55,
	&"glow_faint_alpha": 0.2,
	&"damage_smoke_tint": Color(0.4, 0.38, 0.36),  # P764 round 2 (Michael 2026-12-01: 0.40)
	&"crater_smoke_ms": 8000,
	&"crater_ember_ms": 15000,
	&"crater_sources": 16,
	&"dock_view_milli": 600,
	&"dock_settle_ms": 200,
	&"proj_flame_age": 0.3,  # P883: the exhaust flame's code age.
	&"muzzle_hold_ms": 40,  # P888: the flashes' times (shares and rows: test_effects_layer_flashes).
	&"muzzle_life_ms": 100,
	&"impact_flash_hold_ms": 20,
	&"impact_flash_life_ms": 80,
	&"impact_flash_scale": 0.45,
	&"muzzle_back_default_px": 0.0,  # P896: the muzzle point is the tip itself.
	&"muzzle_default_tiles": 0.36,  # P896: a type with no barrel row.
	&"muzzle_blend_ticks": 3,
	&"proj_shadow_fade": 0.35,  # P885b
	&"proj_pitch": 0.6,
	&"proj_pitch_max": 25.0,
	&"bomb_fall_ms": 450,  # P887: the falling bomb (`test_bomb_fall.gd`).
	&"bomb_tumble_deg": 6.0,
	&"bomb_drop_power": 1.5,
	&"proj_trail_gap_px": 5.0,  # P884: the smoke trail (test_projectile_trail.gd).
	&"proj_trail_points": 14,
	&"proj_trail_alpha": 0.55,
	&"proj_trail_tint": Color(0.55, 0.5, 0.46),
	&"proj_trail_frame_from": 8,
	&"repair_weld_slots": 64,  # P281: the repair effects (test_repair_fx.gd pins the behaviour).
	&"repair_glow_slots": 32,
	&"repair_drone_slots": 8,
	&"repair_lift_px": 10.0,
	&"repair_weld_ms": 600,
	&"repair_weld_flashes": 4,
	&"repair_weld_flash_ms": 120,
	&"repair_weld_halo_px": Vector2(64.0, 28.0),
	&"repair_weld_halo_alpha": 1.0,
	&"repair_weld_core_px": Vector2(28.0, 12.0),
	&"repair_weld_core_alpha": 1.0,
	&"repair_weld_dim": 0.5,
	&"repair_weld_jitter_px": 6.0,
	&"repair_spark_count": Vector2i(5, 8),
	&"repair_spark_ms": 260,
	&"repair_spark_grow": Vector2(1.1, 0.5),
	&"repair_spark_alpha": 1.0,
	&"repair_glow_ms": 1100,
	&"repair_glow_px": Vector2(56.0, 92.0),
	&"repair_glow_alpha": 0.85,
	&"repair_work_flashes": 4,
	&"repair_work_span_ms": 1000,
	&"repair_work_ms": 220,
	&"repair_work_px": Vector2(60.0, 40.0),
	&"repair_work_alpha": 0.9,
	&"repair_drone_out_ms": 600,
	&"repair_drone_hold_ms": 1300,
	&"repair_drone_back_ms": 600,
	&"repair_drone_scale": 1.8,
	&"repair_drone_dock_lift_px": 70.0,
	&"repair_drone_lift_px": 66.0,
	&"repair_drone_bob_px": 2.5,
	&"repair_drone_bob_ms": 800,
	&"repair_drone_fade_ms": 150,
	&"repair_drone_frame_ms": 60,
	&"repair_drone_shadow_alpha": 0.5,
}
const RECOIL: Dictionary[StringName, float] = {
	&"tank_cannon": 3.0,
	&"heavy_cannon": 4.0,
	&"turret_gun": 2.5,
	&"artillery_gun": 5.0,
	&"redoubt_gun": 2.5,
	&"arcline_gun": 4.0,
	&"burst_stack_gun": 2.0,
	&"sky_needle_gun": 1.5,
}
const ROCK: Dictionary[StringName, float] = {
	&"heavy_cannon": 1.0,
	&"artillery_gun": 1.5,
	&"arcline_gun": 1.0,
}
const EMIT_MS: Dictionary[StringName, int] = {&"smoke": 700, &"steam": 600, &"flare": 500}
const EMIT_LIFE_MS: Dictionary[StringName, int] = {&"smoke": 1800, &"steam": 1200, &"flare": 700}
## P148: the ms between the births of each damage puff and the life of each.
## P896: the barrels measured from the baked frames (Vector2 of tiles, rise px; test_muzzle.gd
## measures them again).
const MUZZLE_BARREL: Dictionary[StringName, Vector2] = {
	&"artillery": Vector2(0.8, 18.3),
	&"defence_turret": Vector2(0.72, 4.8),
	&"fossil_aa": Vector2(0.48, 33.0),
	&"heavy_tank": Vector2(1.17, 6.7),
	&"light_tank": Vector2(0.73, 5.8),
	&"renew_aa": Vector2(0.81, 50.3),
	&"renew_artillery": Vector2(0.91, 13.0),
	&"renew_defence": Vector2(1.1, 6.8),
	&"renew_scout": Vector2(0.57, 3.9),
	&"renew_tank": Vector2(1.24, 5.4),
}
const DAMAGE_EMIT_MS: Dictionary[StringName, int] = {
	&"smoke": 700,
	&"soot": 800,
	&"soot_car": 400,
	&"fire": 500,
	&"spark": 400,
	&"exhaust": 600,
	&"crater_smoke": 700,
	&"ember": 900,
}
const DAMAGE_LIFE_MS: Dictionary[StringName, int] = {
	&"smoke": 2000,
	&"soot": 1600,
	&"soot_car": 2000,
	&"fire": 700,
	&"jet": 600,
	&"spark": 500,
	&"exhaust": 1200,
	&"crater_smoke": 2000,
	&"ember": 1800,
}


func test_the_script_defaults_are_the_documented_ones() -> void:
	_check(LifeSettings.new())


func test_the_data_file_writes_every_default_out() -> void:
	var file: LifeSettings = load(PATH) as LifeSettings
	assert_object(file).is_not_null()
	_check(file)
	# Written out, not left to the script's defaults: every field is a line of the file, as
	# input_settings.tres has them, so a tuner sees all of them.
	var text: String = FileAccess.get_file_as_string(PATH)
	for field: StringName in SCALARS:
		assert_str(text).override_failure_message(String(field)).contains("\n%s = " % field)
	for field: String in [
		"recoil_px", "rock_px", "emit_ms", "emit_life_ms", "damage_emit_ms", "damage_life_ms"
	]:
		assert_str(text).override_failure_message(field).contains("\n%s = " % field)


func test_the_settings_have_exactly_the_fields_of_the_core_rows() -> void:
	var fields: Array[String] = []
	for property: Dictionary in LifeSettings.new().get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			fields.append(String(property["name"]))
	fields.sort()
	var expected: Array[String] = [
		"recoil_px",
		"rock_px",
		"emit_ms",
		"emit_life_ms",
		"building_stage_percent",
		"vehicle_stage_percent",
		"damage_burning_points",
		"damage_emit_ms",
		"damage_life_ms",
		# P166: the hit block (its values are pinned in test_hit_fx.gd).
		"hit_chips",
		"hit_chip_fly_px",
		"hit_flash_grow",
		"hit_slots",
		"hit_flash_ms",
		"hit_flash_box_milli",
		"hit_alpha",
		"hit_chip_ms",
		# P165: the collapse block (its values are pinned in test_collapse_settings.gd).
		"collapse_slots",
		"collapse_max",
		"collapse_flash_ms",
		"collapse_fire_puffs",
		"collapse_sink_ms",
		"collapse_sink_steps",
		"collapse_sink_percent",
		"collapse_hide_ms",
		"collapse_dust_ms",
		"collapse_dust_puffs",
		"collapse_dust_life_ms",
		"collapse_dust_rise_px",
		"collapse_dust_grow",
		"collapse_dust_alpha",
		"collapse_spread_milli",
		"collapse_fire_spread_milli",
		"collapse_debris",
		"collapse_debris_ms",
		"collapse_debris_fly_px",
		"collapse_flash_grow",
		"collapse_fire_grow",
		"collapse_alpha",
		"collapse_lift_milli",
		"air_bob_px",
		"air_bob_ms",
		"air_fall_ms",
		"air_fall_drift_milli",
		# Row 209: the rotors (pinned in test_air_rotors.gd).
		"rotor_full_rev_s",
		"rotor_spinup_ms",
		"rotor_spindown_ms",
		# Row 215: the landing (pinned in test_air_landing.gd).
		"rotor_takeoff_ms",
		"air_land_ms",
		"air_takeoff_ms",
		"air_lift_rev_share",
		"air_land_px",
		"collapse_end_ms",
		"crater_scale_milli",
		# P149: the puff block (its values are pinned in test_puff_fx.gd).
		"puff_slots",
		"muzzle_smoke_ms",
		"muzzle_barrel",
		"muzzle_smoke_rise_px",
		"muzzle_smoke_drift_px",
		"muzzle_smoke_grow",
		"muzzle_smoke_alpha",
		"exhaust_ms",
		"exhaust_rise_px",
		"exhaust_drift_px",
		"exhaust_grow",
		"exhaust_alpha",
		"puff_idle_ms",
		# P150: the spark block (its values are pinned in test_site_sparks.gd).
		"spark_ms",
		"spark_life_ms",
		"spark_lift_px",
		"spark_rise_px",
		"spark_grow",
		"spark_alpha",
		# P752: the combat effects' lifetimes (pinned in test_effects_match_time.gd).
		"impact_life_ms",
		"blast_life_ms",
		"impact_hold_ms",
		"blast_hold_ms",
		# P797: the doors (pinned in test_building_doors.gd).
		"door_close_ms",
		"door_hold_max_ms",
		# P801: the refinery's arm (pinned in test_building_doors.gd).
		"arm_swing_ms",
		"pump_frame_ms",
		# P804: the pumping refineries (pinned in test_air_fx_pump.gd).
		"pump_emit_ms",
		"pump_scale",
		# P830: the oil field's pumpjack (pinned in test_pumpjack.gd).
		"pumpjack_frame_ms",
		# P863: the HQ vehicle's fold-out (pinned in test_deploy_view.gd).
		"deploy_brace_percent",
		"deploy_brace_frames",
		"deploy_hide_percent",
		"deploy_rise_steps",
		"deploy_heading_degrees",
		"deploy_dust_puffs",
		"deploy_dust_spread_milli",
		"deploy_dust_gap_ms",
		# P771: the flame ramp, flicker, cooling and the glow colour (test_fx_flames.gd).
		"flame_ramp",
		"flame_flicker",
		"flame_cool",
		"glow_color",
		# P882: the projectile bodies (their values are pinned in test_projectile_layer.gd).
		"proj_kind",
		"proj_px",
		# P883: the missiles' exhaust (pinned in test_projectile_exhaust.gd).
		"proj_tail",
		"proj_rim",
		"proj_flame",
		"proj_core",
		"proj_halo",
		# P888: the flashes' looks and rows (pinned in test_effects_layer_flashes).
		"muzzle_halo",
		"muzzle_back_px",
		"muzzle_core",
		"impact_flash_halo",
		"impact_flash_core",
		"fireball_life_ms",
		"fireball_hold_ms",
		"fireball_size",
		"fireball_rise",
		"fireball_alpha",
		"fireball_cool",
		# P885b: the climb, arc, shadow and pitch (pinned in test_projectile_arc.gd).
		"proj_arc",
		"proj_arc_height",
		"proj_shadow",
		# P887: the weapons that drop a bomb (pinned in test_bomb_fall.gd).
		"bomb_kind",
		"impact_px",
		"bomb_crater_milli",
		"bomb_crater_slots",
		"scorch_slots",
		"scorch_fade_marks",
		# P884: the smoke trail's life and sizes per kind (the scalars are above).
		"proj_trail_ms",
		"proj_trail_size",
		# P886: the shells' hot streak (pinned in test_shell_streak.gd).
		"proj_shell",
		"shell_default",
		"shell_streak",
		"shell_core",
		"shell_glow",
		"shell_age",
		"shell_streak_ms",
		# P886: the fighters' plain tracer (pinned in test_tracer_plain.gd).
		"tracer_plain",
		"tracer_plain_white",
		# P281: the repair effects' lists and rows (pinned in test_repair_fx.gd).
		"glow_tints",
		"repair_looks",
		"repair_glow_blend",
		"repair_spark_fly_px",
	]
	for field: StringName in SCALARS:
		expected.append(String(field))
	expected.sort()
	assert_array(fields).is_equal(expected)


func test_a_consumer_without_settings_falls_back_to_the_data_file_and_keeps_one_it_is_given(
) -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	var file: LifeSettings = load(PATH) as LifeSettings
	var units: UnitLayer = auto_free(UnitLayer.new())
	units.runner = runner
	add_child(units)
	assert_object(units.life).is_same(file)
	var buildings: BuildingLayer = auto_free(BuildingLayer.new())
	buildings.runner = runner
	add_child(buildings)
	assert_object(buildings.life).is_same(file)
	var own: LifeSettings = file.duplicate() as LifeSettings
	var given: UnitLayer = auto_free(UnitLayer.new())
	given.runner = runner
	given.life = own
	add_child(given)
	assert_object(given.life).is_same(own)
	var given_buildings: BuildingLayer = auto_free(BuildingLayer.new())
	given_buildings.runner = runner
	given_buildings.life = own
	add_child(given_buildings)
	assert_object(given_buildings.life).is_same(own)


func test_every_weapon_a_turreted_vehicle_or_a_defence_fires_has_a_recoil_row() -> void:
	# The scan reads data/units and the sheets, not a list typed here: a roster that adds a turreted
	# unit with a new weapon and no row would kick nothing.
	var turreted: Dictionary[StringName, bool] = {}
	for sheet: IsoSheetDef in IsoAtlas.load_sheets():
		if sheet.has_part(&"turret") or sheet.has_part(&"head"):
			turreted[sheet.art_id] = true
	var file: LifeSettings = load(PATH) as LifeSettings
	var found: int = 0
	for path: String in FileScan.list_files(UNITS_DIR, ".tres"):
		var unit: UnitDef = load(path) as UnitDef
		if unit.weapon == null or not turreted.has(unit.type_id):
			continue
		found += 1
		var note: String = "%s fires %s" % [unit.type_id, unit.weapon.id]
		assert_bool(file.recoil_px.has(unit.weapon.id)).override_failure_message(note).is_true()
		assert_float(file.recoil_px[unit.weapon.id]).override_failure_message(note).is_greater(0.0)
	assert_int(found).is_equal(10)  # 4 tanks, 2 artillery, 2 defences, 2 anti-air.


func test_the_simulation_and_the_ai_know_nothing_of_the_life_numbers() -> void:
	var names: Array[String] = ["LifeSettings", "life_settings", "LifeClock", "RigLife"]
	for dir: String in ["res://game/sim", "res://game/ai", "res://native/sim_kernels/src"]:
		for path: String in FileScan.list_files(dir, ".gd") + FileScan.list_files(dir, ".cpp"):
			var text: String = FileAccess.get_file_as_string(path)
			for name: String in names:
				assert_bool(text.contains(name)).override_failure_message(path).is_false()


## `settings` holds every default of the tables above.
func _check(settings: LifeSettings) -> void:
	for field: StringName in SCALARS:
		var note: String = String(field)
		assert_that(settings.get(field)).override_failure_message(note).is_equal(SCALARS[field])
	assert_dict(settings.recoil_px).is_equal(RECOIL)
	assert_dict(settings.rock_px).is_equal(ROCK)
	assert_dict(settings.emit_ms).is_equal(EMIT_MS)
	assert_dict(settings.emit_life_ms).is_equal(EMIT_LIFE_MS)
	assert_dict(settings.muzzle_barrel).is_equal(MUZZLE_BARREL)
	assert_dict(settings.damage_emit_ms).is_equal(DAMAGE_EMIT_MS)
	assert_dict(settings.damage_life_ms).is_equal(DAMAGE_LIFE_MS)
	assert_array(settings.damage_burning_points).is_equal([1, 3])
	for kind: StringName in settings.emit_ms:  # ADR 0027 section 3: at most 4 puffs alive.
		assert_int(settings.emit_ms[kind]).is_greater_equal(500)
		assert_int(settings.emit_life_ms[kind]).is_less_equal(2000)
	assert_int(settings.recoil_back_ms).is_greater(settings.recoil_out_ms)
