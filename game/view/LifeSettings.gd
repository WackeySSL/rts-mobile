class_name LifeSettings
extends Resource
## Every number of the unit-life layer (ADR 0027 section 8, plan 2026-11-02-unit-life.md): view
## only, never loaded by `game/sim` and not in `defs_hash`. The instance is
## `res://data/life_settings.tres`, where all tuning happens; the defaults here are the ones that
## file holds. Every life consumer has `@export var life: LifeSettings` and falls back to that file
## when it is unset, so a number is reachable without a scene edit. A test that wants another value
## calls `duplicate()` first.
## The sections follow the plan's core rows: P136 owns the recoil, P138 the dust, P140 and P142 the
## idle life of rigs, P141 the strikes (P235's sweep fade and warning time sit in that block), P144
## the building animations and P145 the emitters. A row only reads its section; the optional rows
## (P148 and on) append their own fields below.
## The art's own numbers (`stride_milli`, `anim_ms`, `emitters`, `marks`) are in the sheets.

## Reduced effects (ADR 0027, answer 3): drops the ambient (dust, track marks, wrecks, drive rumble,
## look-around, head sweep, stack smoke, steam, flare flames, exhaust, muzzle smoke, the factory
## puff) and keeps what tells the player something (recoil, walking, idle poses, building
## animations, damage smoke, construction sparks, the superweapon effects). Only the perf arena's
## card writes it in a match (P147); the player's switch comes with Phase 5.
@export var reduced: bool = false

## Recoil (P136), per weapon id like `EffectsLayer.flash_px`: how far the turret (or a defence's
## head) kicks back along the aim, in world px at zoom 1, and how far the hull rocks with it (the
## hull and the turret move together by this much, the turret by its own recoil on top). A weapon
## with no row, or 0, does not kick: the squads' rifle and rockets have none because a squad has no
## turret. Every weapon that a turreted vehicle or a defence fires has a row (a data test).
@export var recoil_px: Dictionary[StringName, float] = {
	&"tank_cannon": 3.0,
	&"heavy_cannon": 4.0,
	&"turret_gun": 2.5,
	&"artillery_gun": 5.0,
	&"redoubt_gun": 2.5,
	&"arcline_gun": 4.0,
	&"burst_stack_gun": 2.0,
	&"sky_needle_gun": 1.5,
}
## The hull rock, heavy guns only. A defence has no hull to rock: its body never moves.
@export var rock_px: Dictionary[StringName, float] = {
	&"heavy_cannon": 1.0,
	&"artillery_gun": 1.5,
	&"arcline_gun": 1.0,
}
## Match-time ms after the SHOT: the kick peaks at `recoil_out_ms` and the turret is back on its
## mount at `recoil_back_ms`, then nothing is written. `recoil_back_ms` counts from the shot, not
## from the peak, and is read as at least one ms after the peak.
@export var recoil_out_ms: int = 50
@export var recoil_back_ms: int = 200
## Kicks running at once, per layer (a fixed table, nothing is made per shot). A shot that finds it
## full does not kick: a rig never keeps a stale offset.
@export var kick_slots: int = 128

## Idle life of vehicles and defences (P140, P140b). A vehicle that drove at least half a step in
## the last tick on an order rumbles: its hull and turret shift by up to `drive_shake_px` on each
## axis (whole 0.5 px steps, so 0.5 is the smallest that rumbles), a new offset at most once per
## `drive_shake_ms`. A standing vehicle never shakes; a turreted one with no target turns its turret
## one frame aside for `look_ms`, once in each cycle of `look_every_ms` plus up to
## `look_every_spread_ms` (by `LifeClock.mix`, fixed for a unit); a complete, online defence head
## with no target walks to `sweep_frames` frames either side of its last aim and back, holding each
## frame `sweep_ms`. A 0 in `drive_shake_px`, `look_ms` or `sweep_frames` turns that effect off.
@export var drive_shake_px: float = 0.5
@export var drive_shake_ms: int = 80
@export var look_every_ms: int = 6000
@export var look_every_spread_ms: int = 4000
@export var look_ms: int = 900
@export var sweep_frames: int = 2
@export var sweep_ms: int = 700

## Idle poses of squads (P142): after standing `idle_after_ms` with no target a squad shows an idle
## frame for `idle_ms` once per cycle of `idle_every_ms` plus up to `idle_every_spread_ms`.
@export var idle_after_ms: int = 1500
@export var idle_every_ms: int = 4000
@export var idle_every_spread_ms: int = 3000
@export var idle_ms: int = 600

## `GroundFx` dust (P138): one puff per `dust_every_milli` of travel per vehicle in view, living
## `dust_life_ms`, in `dust_slots` slots of the ring.
@export var dust_every_milli: int = 700
@export var dust_life_ms: int = 600
@export var dust_slots: int = 48

## Strikes (P141): the launch at the building lasts `launch_ms`, the fall from the sky the last
## `fall_ms` before the landing, and the blackout's net lands by `net_land_ms`. `strike_slots`
## is the quota of `StrikeFx`.
@export var launch_ms: int = 700
@export var fall_ms: int = 600
@export var net_land_ms: int = 600
@export var strike_slots: int = 8

## The satellite sweep (P235): the fog fades over `reveal_fade_ms` when the local player's own sweep
## begins, pauses or resumes (both ways, the same time), and the warning line of an enemy's sweep
## stays `reveal_warn_ms`.
@export var reveal_fade_ms: int = 600
@export var reveal_warn_ms: int = 5000

## Building animations (P144): the rate of an own building's animation while the local player's
## power is short (1.0 is the full rate).
@export var low_power_rate: float = 0.5

## `AirFx` emitters (P145), per emitter kind (`smoke`, `steam`, `flare`): the time between puffs
## (at least 500, so an emitter has at most four puffs alive) and a puff's life (at most 2000),
## then how far smoke and steam rise and drift in their life, in world px, and the ring's quota.
@export var emit_ms: Dictionary[StringName, int] = {&"smoke": 700, &"steam": 600, &"flare": 500}
@export
var emit_life_ms: Dictionary[StringName, int] = {&"smoke": 1800, &"steam": 1200, &"flare": 700}
## While a refinery pumps (a tanker docked at its bay, `DockView.bay_busy`; plan P804): the time
## between its emitters' puffs per kind (held to the same 500 ms floor; a kind not named keeps its
## `emit_ms`) and the size of each such puff, times its frame (the Oil Works' flare burns bigger,
## the Salt Hall's pans steam more). `reduced` has no ambient puffs, so no pumping ones either.
@export var pump_emit_ms: Dictionary[StringName, int] = {&"steam": 500, &"flare": 500}
@export var pump_scale: Dictionary[StringName, float] = {&"steam": 1.5, &"flare": 1.4}
@export var emit_rise_px: float = 24.0
@export var emit_drift_px: float = 6.0
@export var emitter_slots: int = 80

## The tanker at its bay (`DockView`, ADR 0060 section 10, P800): the farthest a docked rig is
## drawn from its sim position, milli-tiles, and the blend in and out, ms of match time.
@export var dock_view_milli: int = 600
@export var dock_settle_ms: int = 200

## `GroundFx` dust, the rest of its numbers (P138): a puff is born `dust_back_milli` behind the
## vehicle's position, along the way it came, grows from `dust_grow_from` to `dust_grow_to` times
## the frame's size and fades from `dust_alpha` to 0 in its life. A `dust_every_milli` of 0 turns
## the dust behind vehicles off (the puff at a factory's exit stays, P150); a `dust_slots` of 0
## turns both off.
@export var dust_back_milli: int = 300
@export var dust_alpha: float = 0.8
@export var dust_grow_from: float = 0.6
@export var dust_grow_to: float = 1.2

## `StrikeFx`, the rest of its numbers (P141): the lance (or the seed) rises `strike_rise_px` in
## `launch_ms` and fades, the launch flash lasts `launch_flash_ms`; the shadow of the falling lance
## grows from `fall_shadow_from` of its size to the full one and to `fall_shadow_alpha`; the
## launch's ring of dust grows to `launch_ring_grow_to` times its size; the net starts
## `net_scale_from` times its size, lands at full size with `net_alpha`, then settles as a ring for
## `net_settle_ms` (the interior fades faster than the ring of its boundary cells; the landing
## flash and the glints fade too).
@export var strike_rise_px: float = 96.0
@export var launch_flash_ms: int = 250
@export var fall_shadow_from: float = 0.4
@export var fall_shadow_alpha: float = 0.5
@export var net_scale_from: float = 1.6
@export var net_alpha: float = 0.9
@export var net_settle_ms: int = 500
@export var launch_ring_grow_to: float = 2.0

## `AirFx`, the rest of its numbers (P145): a puff of smoke or steam grows from `emit_grow_from` to
## `emit_grow_to` times its frame while it rises and drifts; a flame stays on its point and goes
## from `emit_flame_from` to `emit_flame_to` times its frame. Smoke and steam fade from `emit_alpha`
## to 0 in the puff's life; a flame holds `emit_alpha` until the next flame is born and fades in
## the overlap that is left. An `emit_ms` of 0 for a kind, or an `emitter_slots` of 0, turns it off.
@export var emit_alpha: float = 0.85
@export var emit_grow_from: float = 0.6
@export var emit_grow_to: float = 1.2
@export var emit_flame_from: float = 1.0
@export var emit_flame_to: float = 0.7

## Damage stages (P159, ADR 0029 section 2, ADR 0028 section 8): the lines of the stages as
## `[P1, P2]`, strict "under" (`BuildingDamage.stage_of`): hp x 100 below max x P1 is SKADET (stage
## 1) and below max x P2 KRITISK (stage 2). One list per kind; a data test holds 100 > P1 > P2 > 0.
@export var building_stage_percent: PackedInt32Array = PackedInt32Array([67, 34])
@export var vehicle_stage_percent: PackedInt32Array = PackedInt32Array([50, 25])
## Sprite writes a frame may spend on stage changes, and the part of them that is the buildings'
## (the rest is the vehicles'): a fixed split, so the result never depends on which layer runs
## first. The vehicle layer (P161) reads its share as `damage_writes_per_frame -
## damage_building_writes`.
@export var damage_writes_per_frame: int = 60
@export var damage_building_writes: int = 20

## Vehicle overlays (P161, ADR 0028 sections 4 and 8): whether a vehicle at stage 2 hangs a loose
## part. Off drops its region, visibility, position and flip writes (the fallback if P162's worst
## frame passes 150); the scar stays.
@export var damage_loose: bool = true
## Damage particles (P148, ADR 0029 sections 6 and 13, ADR 0028 section 6). The damage ring holds
## `damage_slots` puffs. A building at SKADET burns `damage_burning_points[0]` of its damage points
## and at KRITISK up to `[1]`; a data test holds each stage's smoke (points x ceil(life / emit))
## under `damage_smoke_cap`. `damage_emit_ms` and `damage_life_ms` are keyed by the puff: `smoke`
## (SKADET), `soot` (KRITISK), `fire`, `spark` and `exhaust` (a vehicle's trail); `jet` has a life
## only, since a jet is born with the fire at its point. A
## KRITISK fire and its glow are `damage_fire_scale` times their frame, a vehicle's fire
## `damage_vehicle_fire_scale`. A building's smoke and soot (SKADET, KRITISK) rise
## `damage_smoke_rise_px` and start at `damage_smoke_alpha` (P891: they lift off the roof and thin
## out instead of sitting on the body); a vehicle's exhaust and soot (`soot_car`) rise
## `damage_rise_px` from `emit_alpha`, and every damage puff drifts `emit_drift_px`; a
## spark rises `damage_spark_rise_px`. A glow's alpha is `glow_weak_alpha` (SKADET),
## `glow_strong_alpha` (KRITISK) or `glow_faint_alpha` (a crater). A glow is steady: one per burning
## point, born again the tick the last one ends, each living the ticks of its fire's (or ember's)
## `damage_emit_ms`, so at most one glow per point shows.
## Craters (ADR 0029 section 6; P165 adds them): a source of a fallen building smokes
## (`crater_smoke`) for `crater_smoke_ms` and glows with embers (`ember`) for `crater_ember_ms`; at
## most `crater_sources` are alive at once, the oldest ends first.
@export var damage_slots: int = 80
@export var damage_burning_points: PackedInt32Array = PackedInt32Array([1, 3])
@export var damage_smoke_cap: int = 30
@export var damage_emit_ms: Dictionary[StringName, int] = {
	&"smoke": 700,
	&"soot": 800,
	&"soot_car": 400,
	&"fire": 500,
	&"spark": 400,
	&"exhaust": 600,
	&"crater_smoke": 700,
	&"ember": 900,
}
@export var damage_life_ms: Dictionary[StringName, int] = {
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
@export var damage_fire_scale: float = 1.6
@export var damage_vehicle_fire_scale: float = 0.8
@export var damage_rise_px: float = 28.0
@export var damage_smoke_rise_px: float = 64.0
@export var damage_smoke_alpha: float = 0.6
@export var damage_spark_rise_px: float = 14.0
@export var glow_weak_alpha: float = 0.3
@export var glow_strong_alpha: float = 0.55
@export var glow_faint_alpha: float = 0.2
## The colour `DamageFx` multiplies its smoke and crater smoke by (the pale baked `smoke` strip is
## nearly invisible on olive ground, and SKADET's smoke is that building's only damage cue).
@export var damage_smoke_tint: Color = Color(0.4, 0.38, 0.36)
@export var crater_smoke_ms: int = 8000
@export var crater_ember_ms: int = 15000
@export var crater_sources: int = 16

## Hit feedback (P166, ADR 0029 sections 7 and 13): a shot that hits a shown building draws a white
## `hit_flash` for `hit_flash_ms` (growing from `hit_flash_grow.x` to `.y` times its frame, at
## `hit_alpha`) inside the middle `hit_flash_box_milli` (of 1000) of the building's `frame_box`, and
## `hit_chips[0]` to `[1]` chips that fly out for `hit_chip_ms`, each along one of the
## `hit_chip_fly_px` (east, up; at most five). The hit ring holds `hit_slots` of them.
@export var hit_slots: int = 16
@export var hit_flash_ms: int = 60
@export var hit_flash_box_milli: int = 500
@export var hit_flash_grow: Vector2 = Vector2(0.7, 1.2)
@export var hit_alpha: float = 1.0
@export var hit_chips: PackedInt32Array = PackedInt32Array([3, 5])
@export var hit_chip_ms: int = 350
@export var hit_chip_fly_px: PackedVector2Array = PackedVector2Array(
	[
		Vector2(-14.0, 10.0),
		Vector2(-6.0, 18.0),
		Vector2(0.0, 22.0),
		Vector2(6.0, 18.0),
		Vector2(14.0, 10.0),
	]
)

## The collapse of a building shot to pieces (P165, ADR 0029 sections 8, 10 and 13), on match time
## from its DIED tick: at 0 the picture's `Anim` and `Head` go, a `hit_flash` of
## `collapse_flash_grow` times its frame and `collapse_fire_puffs[0]` to `[1]` `fire` puffs burn for
## `collapse_flash_ms`;
## the body and its patch sink in `collapse_sink_steps` steps from `collapse_sink_ms[0]` to `[1]`,
## to `collapse_sink_percent` of the picture's rise; `collapse_dust_puffs` `dust_cloud` puffs, each
## living `collapse_dust_life_ms`, are born inside `collapse_dust_ms` along the footprint diamond
## (`collapse_spread_milli` of 1000 of it; the fire puffs `collapse_fire_spread_milli`) and rise
## `collapse_dust_rise_px`; `collapse_debris[0]` to `[1]` chips fly out for `collapse_debris_ms`,
## each along one of the `collapse_debris_fly_px`; the node is hidden at `collapse_hide_ms` and
## freed at `collapse_end_ms`. The flash and the fire stand at `collapse_lift_milli` of 1000 of the
## picture's rise. The collapses that run share the ring: each gets at most `collapse_slots / n`
## puffs, dust first, then the flash, the fire and the debris. At most `collapse_max` run at once.
## `crater_scale_milli` is the crater's size by building type, in thousandths of the footprint's
## crater (a type with no entry has 1000).
@export var collapse_slots: int = 40
@export var collapse_max: int = 16
@export var collapse_flash_ms: int = 250
@export var collapse_fire_puffs: PackedInt32Array = PackedInt32Array([2, 3])
@export var collapse_sink_ms: PackedInt32Array = PackedInt32Array([250, 700])
@export var collapse_sink_steps: int = 6
@export var collapse_sink_percent: int = 60
@export var collapse_hide_ms: int = 700
@export var collapse_dust_ms: PackedInt32Array = PackedInt32Array([250, 900])
@export var collapse_dust_puffs: int = 8
@export var collapse_dust_life_ms: int = 450
@export var collapse_dust_rise_px: float = 18.0
@export var collapse_dust_grow: Vector2 = Vector2(0.8, 1.5)
@export var collapse_dust_alpha: float = 0.8
@export var collapse_spread_milli: int = 700
@export var collapse_fire_spread_milli: int = 350
@export var collapse_debris: PackedInt32Array = PackedInt32Array([6, 8])
@export var collapse_debris_ms: int = 450
@export var collapse_debris_fly_px: PackedVector2Array = PackedVector2Array(
	[
		Vector2(-26.0, 8.0),
		Vector2(-18.0, 22.0),
		Vector2(-8.0, 30.0),
		Vector2(0.0, 34.0),
		Vector2(8.0, 30.0),
		Vector2(18.0, 22.0),
		Vector2(26.0, 8.0),
		Vector2(0.0, 18.0),
	]
)
@export var collapse_flash_grow: Vector2 = Vector2(1.4, 2.6)
@export var collapse_fire_grow: Vector2 = Vector2(1.2, 0.8)
@export var collapse_alpha: float = 1.0
@export var collapse_lift_milli: int = 500
@export var collapse_end_ms: int = 900
@export
var crater_scale_milli: Dictionary[StringName, int] = {&"refinery": 1500, &"renew_refinery": 1500}

## Muzzle smoke and exhaust puffs (P149, ADR 0027 sections 3 and 8): the small puffs of `AirFx`'s
## `PuffFx` ring, `puff_slots` of them for muzzle smoke, exhaust and (P150) construction sparks,
## each living at most 500 ms. A SHOT of a weapon that fires a projectile (a cannon, artillery or a
## rocket; the rifle does not) leaves a `puff` `muzzle_smoke_ms` long at the flash's point, the
## barrel's tip (`muzzle_barrel`, below). A vehicle that
## starts to drive puffs `exhaust` once from its exhaust point; one that stands puffs again every
## `puff_idle_ms.x` to `.y` ms, a time of its own by `LifeClock.pick` (an `x` of 0 or less turns
## idle puffs off). A puff rises `*_rise_px` and drifts east `*_drift_px` while it grows from
## `*_grow.x` to `.y` times its frame and fades from `*_alpha` to 0. A `puff_slots` of 0, or a
## `muzzle_smoke_ms` or `exhaust_ms` of 0, turns it off.
@export var puff_slots: int = 24
@export var muzzle_smoke_ms: int = 300
## The barrel of every type with a turning turret or head (P896): `muzzle_barrel[type id]` is
## `Vector2(tiles, rise_px)`, the barrel's length in GROUND tiles from the turn pivot and the height
## of its centre line above the pivot in world px, both measured from the baked frames (the
## muzzle suites repeat the measure). `Muzzle.point` starts at the pivot (the hull's mount), goes
## the length along the shot's bearing, projects it and lifts it by the rise. A type with no row,
## its turret part of its hull, uses `muzzle_default_tiles` from the hull's centre at the sheet's
## `muzzle_lift_px`. Flash, tracer, muzzle smoke and the shell's start all use that one point; the
## shell blends from it into the sim's path over `muzzle_blend_ticks` ticks.
@export var muzzle_default_tiles: float = 0.36
@export var muzzle_blend_ticks: int = 3
@export var muzzle_barrel: Dictionary[StringName, Vector2] = {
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
@export var muzzle_smoke_rise_px: float = 10.0
@export var muzzle_smoke_drift_px: float = 4.0
@export var muzzle_smoke_grow: Vector2 = Vector2(0.7, 1.5)
@export var muzzle_smoke_alpha: float = 0.8
@export var exhaust_ms: int = 500
@export var exhaust_rise_px: float = 8.0
@export var exhaust_drift_px: float = 3.0
@export var exhaust_grow: Vector2 = Vector2(0.7, 1.4)
@export var exhaust_alpha: float = 0.8
@export var puff_idle_ms: Vector2i = Vector2i(3000, 5000)

## Construction sparks (P150, ADR 0027 sections 3 and 8): a site (`build_left` above 0) the player
## is shown throws a `spark` every `spark_ms` from a `LifeClock.mix` spot of its footprint, lifted
## `spark_lift_px` onto the framework. A spark lives `spark_life_ms` (at most 500) in the ring of
## `puff_slots`, rises `spark_rise_px`, grows from `spark_grow.x` to `.y` times its frame and fades
## from `spark_alpha` to 0. A `spark_ms` or `spark_life_ms` of 0 turns the sparks off; `reduced`
## keeps them. The dust puff at a factory's exit is `GroundFx`'s dust (`dust_*`, `dust_slots`).
@export var spark_ms: int = 200
@export var spark_life_ms: int = 300
@export var spark_lift_px: float = 16.0
@export var spark_rise_px: float = 10.0
@export var spark_grow: Vector2 = Vector2(1.0, 0.5)
@export var spark_alpha: float = 1.0

## Aircraft (P243, ADR 0036 section 15, `AirLayer`): a flyer's hover bobs `air_bob_px` up and down
## with the period `air_bob_ms` (a 0 in either turns the bob off; `reduced` too). A flyer that dies
## in sight falls for `air_fall_ms` of match time, drifting `air_fall_drift_milli` along its
## heading, and bursts where it lands.
@export var air_bob_px: float = 1.5
@export var air_bob_ms: int = 2400
@export var air_fall_ms: int = 700
@export var air_fall_drift_milli: int = 1500

## Rotors (row 209, `RotorSpin`): the main rotor turns `rotor_full_rev_s` in the air and spins down
## to 0 once the craft has landed on its pad (row 215). A new rig starts at its target speed; from
## there the speed eases up at full speed per `rotor_spinup_ms` (per `rotor_takeoff_ms` on a
## take-off from the pad) and down (a fall, a landing) at full speed per `rotor_spindown_ms`. The
## full speed stays under the strobe limit of the five-blade Skyhauler at 25 fps (a frame of 40 ms):
## 2.0 rev/s is 28.8 degrees a frame there, under 36 (half its 72 degree blade spacing). `reduced`
## keeps the spin.
@export var rotor_full_rev_s: float = 2.0
@export var rotor_spinup_ms: int = 1200
@export var rotor_spindown_ms: int = 1400
@export var rotor_takeoff_ms: int = 400

## Landing (row 215, `AirLayer`, `docs/plans/2026-12-16-landing-on-the-pad.md`): a craft parked on
## its home airfield (`RotorSpin.parked`) sets down over `air_land_ms`, its lift easing from its
## `fly_px` to `air_land_px` of its type: px at zoom 1 that put its wheels or skids on its
## airfield's pad top (`test_air_landing.gd` holds them to the models). A type not listed (the jets)
## never lands. A take-off climbs from the tick the sim moves the craft, over `air_takeoff_ms`, on
## an ease-in curve (the power `air_takeoff_curve`), so the hull is off the deck before it has moved
## far, while the rotor spins up beside it (`rotor_takeoff_ms`).
@export var air_land_ms: int = 900
@export var air_takeoff_ms: int = 400
@export var air_takeoff_curve: float = 1.4
@export var air_land_px: Dictionary[StringName, float] = {
	&"fossil_transport": -6.0, &"renew_transport": -4.0
}

## Combat effects (P752, ADR 0059, `EffectsLayer`): the lifetimes in ms of match time of an impact's
## puff and of a blast's burst (a vehicle's death, a rupture, a mine, a splash, a flyer's crash):
## the length of their flipbooks (P765). The flash, the tracer and the infantry fade keep their
## STYLE.md lifetimes in `EffectsLayer`.
@export var impact_life_ms: int = 500
@export var blast_life_ms: int = 1400
## How long they hold full alpha before a linear fade to the end of the life (P765 round 2).
@export var impact_hold_ms: int = 0
@export var blast_hold_ms: int = 300

## Doors (P797, ADR 0060 sections 6 and 8, `BuildingDoors`): a gate closes over `door_close_ms` of
## match time once no unit leaves through it, and holds open at most `door_hold_max_ms` while one
## is inside the footprint. Starting points for Michael's gates (P798, P799).
@export var door_close_ms: int = 300
@export var door_hold_max_ms: int = 2000
## A refinery's arm (P801, ADR 0060 section 10): it swings out and lifts back over `arm_swing_ms`
## of match time (4 ticks), and while a tanker pumps its last two frames (the connected hose and the
## pump lamp) alternate every `pump_frame_ms`.
@export var arm_swing_ms: int = 267
@export var pump_frame_ms: int = 180

## The oil field's pumpjack (P830): how long each of its `GroundAtlas.PUMPJACK_FRAMES` frames shows,
## ms of match time, so one slow nod takes 12 x this. It nods while its field holds oil and stands
## still when the field is dry and under `reduced`.
@export var pumpjack_frame_ms: int = 400

## The HQ vehicle's fold-out (P863, ADR 0063 section 9, `DeployView`), a function of the set-up's
## progress (`ready_tick` against the type's deploy ticks): the first `deploy_brace_percent` of it
## the vehicle turns, view only, to the grid angle `deploy_heading_degrees` (45: toward the camera)
## and plays `deploy_brace_frames` brace frames in that heading; the collapse dust ring starts
## where the bracing ends; at `deploy_hide_percent` the vehicle hides under the dust and the
## Headquarters' own picture rises in `deploy_rise_steps` region trims to the swap, where it stands
## whole. `reduced` has no steps: the picture shows whole at the hide, with one dust puff.
@export var deploy_brace_percent: int = 40
@export var deploy_brace_frames: int = 3
@export var deploy_hide_percent: int = 50
@export var deploy_rise_steps: int = 6
@export var deploy_heading_degrees: int = 45
## The rise's dust (P863 round 2): a row of `deploy_dust_puffs` dust puffs on the cut line (the
## footprint's front corner), across `deploy_dust_spread_milli` of the footprint's width, born
## every `deploy_dust_gap_ms` from the end of the bracing to the swap.
@export var deploy_dust_puffs: int = 7
@export var deploy_dust_spread_milli: int = 700
@export var deploy_dust_gap_ms: int = 150

## The flames, the glow and the jet (P771, ADR 0059, `fx_uber.gdshader`): the blackbody ramp's five
## stops from cold to hot (deep red, red, orange, yellow, yellow-white), how much the flicker may
## widen or narrow a flame (a share of its width), how fast a flame's age cools it (heat lost over
## its life) and the glow's colour. Look numbers, held to the colour rule of ADR 0059 (at most
## 25 % of a flame's opaque texels in the 1.6 to 45.3 degree hue band at saturation 0.30 or more).
@export var flame_ramp: PackedColorArray = PackedColorArray(
	[
		Color(0.35, 0.02, 0.0),
		Color(0.85, 0.12, 0.02),
		Color(1.0, 0.42, 0.05),
		Color(1.0, 0.88, 0.32),
		Color(1.0, 0.97, 0.78),
	]
)
@export var flame_flicker: float = 0.35
@export var flame_cool: float = 0.25
@export var glow_color: Color = Color(0.8, 0.32, 0.06)
## The stops of the tinted glow (P281, shader mode 7): warm gold, mint, white-blue.
@export var glow_tints: PackedColorArray = PackedColorArray(
	[Color(1.0, 0.72, 0.3), Color(0.35, 0.95, 0.72), Color(0.85, 0.93, 1.0)]
)

## The projectile bodies (P882, plan `docs/plans/2026-12-01-projectile-look.md`): which body a
## weapon's shot is drawn as, per weapon id, a kind of `FxPage.PROJ_FACTION`. Only the two missiles
## have one: every other weapon with a projectile is a shell, drawn as a hot streak (`proj_shell`
## below, P886; a hitscan weapon has no slot). Then how big each kind is drawn, per kind: the
## width of its frame in world px at zoom 1 (the frame's height follows at its aspect); the
## defaults are the frame's own size at the 2x art, half its canvas.
@export var proj_kind: Dictionary[StringName, StringName] = {
	&"breaker_rocket": &"breaker_missile",
	&"rocket": &"wildcatter_rocket",
}
@export var proj_px: Dictionary[StringName, float] = {
	&"breaker_missile": 29.0,
	&"wildcatter_rocket": 27.0,
	&"bomb": 22.0,
}
## The shell's hot streak (P886, plan `docs/plans/2026-12-01-projectile-look.md` section 2 point
## 6; `ShellStreak`), which every weapon with a projectile and no `proj_kind` row is drawn as: a
## small bright core on the shell's position and, behind it along the heading, a streak that fades
## towards its tail, both coded quads of the FX uber shader (`JET`, hot at its base). `proj_shell`
## names a class per weapon id (the ground cannons `ground`, the two AA guns `aa`); a weapon without
## a row has `shell_default`. Per class, sizes in world px at zoom 1: `shell_streak` is (width,
## alpha, shortest and longest length): the length is the distance the shell flies in
## `shell_streak_ms` of match time (50 ms, three frames at 60 fps) on the screen, held between the
## two; `shell_core` is (length, width, alpha) of the white-yellow core; `shell_glow` is (width,
## alpha) of the orange glow (the shader's GLOW in `glow_color`) laid over the streak's length,
## which gives the streak its colour; `shell_age` cools the streak's flame (`FxShade.encode`, 0
## hot to 1): the AA class is thinner, brighter and hotter. Under reduced effects (no material) the
## same sizes are two plain lines in the ramp's orange and white-yellow stops.
@export var proj_shell: Dictionary[StringName, StringName] = {
	&"tank_cannon": &"ground",
	&"heavy_cannon": &"ground",
	&"turret_gun": &"ground",
	&"redoubt_gun": &"ground",
	&"artillery_gun": &"ground",
	&"arcline_gun": &"ground",
	&"burst_stack_gun": &"aa",
	&"sky_needle_gun": &"aa",
}
@export var shell_default: StringName = &"ground"
@export var shell_streak: Dictionary[StringName, Vector4] = {
	&"ground": Vector4(4.0, 1.0, 30.0, 40.0),
	&"aa": Vector4(2.4, 1.0, 26.0, 38.0),
}
@export var shell_core: Dictionary[StringName, Vector3] = {
	&"ground": Vector3(9.0, 4.5, 1.0),
	&"aa": Vector3(7.0, 3.4, 1.0),
}
@export var shell_glow: Dictionary[StringName, Vector2] = {
	&"ground": Vector2(20.0, 1.0),
	&"aa": Vector2(14.0, 1.0),
}
@export var shell_age: Dictionary[StringName, float] = {
	&"ground": 1.0,
	&"aa": 0.15,
}
@export var shell_streak_ms: int = 50
## Weapons whose tracer (a hitscan shot's line, `EffectsLayer`) is one bright line with no dark
## outline pass (P886: the fighters'), and how far towards white that line's colour is blended, so
## it holds on sand without the outline. The other hitscan weapons keep the outlined line.
@export var tracer_plain: Array[StringName] = [&"glint_gun", &"torchjet_gun"]
@export_range(0.0, 1.0) var tracer_plain_white: float = 0.5
## The falling bomb (P887, `BombFall`): which body a bomber's hitscan weapon drops instead of its
## tracer, per weapon id (a kind of `FxPage.PROJ_FACTION`; a weapon without a row keeps the
## tracer), how long it falls from the bomber to the target, ms of match time, and how far it
## tumbles either way while it falls, degrees.
@export var bomb_kind: Dictionary[StringName, StringName] = {
	&"drillhead_bombs": &"bomb",
	&"sunfall_bombs": &"bomb",
}
@export var bomb_fall_ms: int = 450
@export var bomb_tumble_deg: float = 6.0
## The bomb's drop: its height is the release height times 1 - t ^ this, t the share of the fall
## (2 would be a free fall from rest; 1.5 leaves the belly sooner and reads as a bomb, not a lob).
@export var bomb_drop_power: float = 1.5
## The blast of a bomb at its landing (P753, ADR 0059 section 6): a burst (P773's fireball over
## P765's smoke) `impact_px` world px wide per weapon id, its ground point the target's, and a
## crater of ground radius `bomb_crater_milli` there. The craters are a pooled ring of
## `bomb_crater_slots` in `DecalLayer`; a weapon without a row draws no blast and no crater.
@export var impact_px: Dictionary[StringName, float] = {
	&"drillhead_bombs": 96.0,
	&"sunfall_bombs": 96.0,
}
@export var bomb_crater_milli: int = 600
@export var bomb_crater_slots: int = 16
## The scorch a shell's IMPACT on the ground leaves (P753, ADR 0059 section 6): the crater sheet's
## shell scorch in `DecalLayer`'s pooled ring of `scorch_slots`. The oldest `scorch_fade_marks` of a
## ring fade by rank, each 1 / (`scorch_fade_marks` + 1) fainter than the next, so the mark a new
## one replaces is already faint at any rate of fire. The bomb craters' ring fades the same way.
@export var scorch_slots: int = 48
@export var scorch_fade_marks: int = 8

## The hot exhaust of a missile (P883, plan `docs/plans/2026-12-01-projectile-look.md` section 2,
## point 3), per kind of `proj_px`. `proj_tail` is how far behind the body's centre its nozzle is,
## in tiles along the heading (the P881 models: the nozzle ring's end, 0.27 and 0.25). Three parts
## hang on that point, drawn additive through the FX uber shader (`ProjectileExhaust`), sizes in
## world px at zoom 1: the flame (x length, y width, z alpha), a JET lying back along the heading;
## the core (x length, y width, z alpha), a shorter, fatter, hotter JET at the nozzle, white-yellow
## by the shader's ramp; the halo (x diameter, y alpha, z how far behind the nozzle its centre
## lies), the shader's radial GLOW in `glow_color`. A kind without a row has no exhaust.
@export var proj_tail: Dictionary[StringName, float] = {
	&"breaker_missile": 0.27,
	&"wildcatter_rocket": 0.25,
}
## `proj_rim` is what the body's visible tail reaches past that point on the screen, px: the nozzle
## ring's end cap is an ellipse that sticks out past its centre, 1.4 to 2.6 px at 16 headings.
@export var proj_rim: Dictionary[StringName, float] = {
	&"breaker_missile": 2.3,
	&"wildcatter_rocket": 2.3,
}
@export var proj_flame: Dictionary[StringName, Vector3] = {
	&"breaker_missile": Vector3(13.0, 6.0, 0.95),
	&"wildcatter_rocket": Vector3(12.0, 6.0, 0.95),
}
@export var proj_core: Dictionary[StringName, Vector3] = {
	&"breaker_missile": Vector3(6.0, 4.0, 1.0),
	&"wildcatter_rocket": Vector3(5.0, 4.0, 1.0),
}
@export var proj_halo: Dictionary[StringName, Vector3] = {
	&"breaker_missile": Vector3(18.0, 0.6, 3.0),
	&"wildcatter_rocket": Vector3(17.0, 0.6, 3.0),
}
## The age the exhaust's flame is coded with (`FxShade.encode`, 0 to 1): it cools the flame by
## `flame_cool` times this, orange at its tip where the core (age 0) is white-yellow.
@export_range(0.0, 1.0) var proj_flame_age: float = 0.3

## Muzzle and impact flashes (P888, plan `docs/plans/2026-12-01-projectile-look.md` section 2 point
## 8, `EffectsLayer`), through the FX uber shader. A muzzle flash (every SHOT of a weapon with a
## `flash_px` row) holds full alpha for `muzzle_hold_ms` of match time, then fades linearly to 0 at
## `muzzle_life_ms` (STYLE.md: 40 and 100). It is a GLOW halo and a JET core along the shot's
## heading, white-yellow at age 0; the sizes are shares of the weapon's `flash_px` side:
## `muzzle_halo` (x diameter, y alpha, z how far along the core its centre lies, a share of the
## core's length) and `muzzle_core` (x length, y width, z alpha). The core's base stands on the
## barrel tip, which is now the muzzle point itself (`Muzzle.point`, P896), so `muzzle_back_px` (per
## weapon id, else `muzzle_back_default_px`) is 0 and stays for a weapon whose core should start
## nearer the shooter.
@export var muzzle_hold_ms: int = 40
@export var muzzle_life_ms: int = 100
@export var muzzle_halo: Vector3 = Vector3(1.6, 0.8, 0.25)
@export var muzzle_core: Vector3 = Vector3(0.7, 0.6, 1.0)
@export var muzzle_back_px: Dictionary[StringName, float] = {}
@export var muzzle_back_default_px: float = 0.0
## The short bright flash where a projectile lands (an IMPACT), on top of the dust: a radial burst
## of two GLOWs on the ground point (no jet, so no hard edge), held for `impact_flash_hold_ms` and
## gone at `impact_flash_life_ms`. Its base side is the dust's width (`EffectsLayer.puff_px`) or,
## for a splash, the damage circle's, times `impact_flash_scale`; `impact_flash_halo` and
## `impact_flash_core` (x diameter, y alpha) are shares of that side.
@export var impact_flash_hold_ms: int = 20
@export var impact_flash_life_ms: int = 80
@export var impact_flash_scale: float = 0.45
@export var impact_flash_halo: Vector2 = Vector2(1.0, 0.8)
@export var impact_flash_core: Vector2 = Vector2(0.5, 1.0)
## The fireball of a blast (P773): every burst (a vehicle's death, a flyer's crash, a rupture, a
## mine and a splash) draws an additive `FxShade.Mode.FIREBALL` over its smoke, its foot on the
## ground point. It swells from `fireball_size.x` to `fireball_size.y` of the burst's width over
## `fireball_life_ms`, holds full alpha (`fireball_alpha`) for `fireball_hold_ms` and fades out by
## its end; its centre stands `fireball_rise` of its diameter above the ground point. Its age cools
## it by `fireball_cool` through the flame ramp, white-hot at birth and red near the end. Reduced
## effects draw no fireball (the smoke stays).
@export var fireball_life_ms: int = 600
@export var fireball_hold_ms: int = 120
@export var fireball_size: Vector2 = Vector2(0.35, 0.8)
@export var fireball_rise: float = 0.45
@export_range(0.0, 1.0) var fireball_alpha: float = 1.0
@export var fireball_cool: float = 0.9
## The climb and arc of a shot (P885b, plan `docs/plans/2026-12-01-projectile-look.md` section 2
## point 5), read by `ProjectileArc`. `proj_arc` names a profile per weapon id: the artillery's
## shells `lob`, the two missiles `climb`, every other weapon none (a flat, level flight). A
## profile's row in `proj_arc_height` is (height in px per px of the shot's range on the screen,
## cap in px, climb time in ms): with a climb time of 0 the shell lobs in a parabola, peaking at the
## middle of its flight; above 0 the missile rises for that long and then sinks gently to the aim.
## `proj_shadow` is the ground ellipse under it, per profile: (width in px, alpha); it is as high as
## the ground flatten makes it (a 2:1 ellipse) and shrinks and fades by `proj_shadow_fade` at the
## peak. The body tilts by `proj_pitch` times the slope of its arc on the screen, at most
## `proj_pitch_max` degrees. The shadow is skipped under reduced effects, the arc is not.
@export var proj_arc: Dictionary[StringName, StringName] = {
	&"artillery_gun": &"lob",
	&"arcline_gun": &"lob",
	&"breaker_rocket": &"climb",
	&"rocket": &"climb",
}
@export var proj_arc_height: Dictionary[StringName, Vector3] = {
	&"lob": Vector3(0.2, 70.0, 0.0),
	&"climb": Vector3(0.09, 20.0, 250.0),
}
@export var proj_shadow: Dictionary[StringName, Vector2] = {
	&"lob": Vector2(28.0, 0.6),
	&"climb": Vector2(16.0, 0.5),
}
@export_range(0.0, 1.0) var proj_shadow_fade: float = 0.35
@export_range(0.0, 1.0) var proj_pitch: float = 0.6
@export_range(0.0, 90.0) var proj_pitch_max: float = 25.0

## The smoke trail of a missile (P884, plan `docs/plans/2026-12-01-projectile-look.md` section 2
## point 4, `ProjectileTrail`), per kind of `proj_tail`: `proj_trail_ms` is how long a puff lasts,
## from its spawn to its last frame (a kind without a row, or 0, has no trail); `proj_trail_size`
## the visible width of a puff in world px at zoom 1 at its birth (x) and at its end (y). Then for
## every kind: a puff is spawned each `proj_trail_gap_px` the nozzle moves, `proj_trail_points` of
## them are kept per projectile slot (the ring; the oldest are overwritten), `proj_trail_alpha` is
## the alpha of a fresh puff (it fades to 0 over the life and along the ring), `proj_trail_tint`
## multiplies the baked grey `smoke` strip into a warm grey, and the puff plays the strip from
## `proj_trail_frame_from` (its late frames, the wide ones) to the last. `reduced` halves the
## points and doubles the gap.
@export var proj_trail_ms: Dictionary[StringName, int] = {
	&"breaker_missile": 420,
	&"wildcatter_rocket": 380,
}
@export var proj_trail_size: Dictionary[StringName, Vector2] = {
	&"breaker_missile": Vector2(9.0, 20.0),
	&"wildcatter_rocket": Vector2(8.0, 18.0),
}
@export_range(1.0, 32.0) var proj_trail_gap_px: float = 5.0
@export_range(2, 32) var proj_trail_points: int = 14
@export_range(0.0, 1.0) var proj_trail_alpha: float = 0.55
@export var proj_trail_tint: Color = Color(0.55, 0.5, 0.46)
@export_range(0, 15) var proj_trail_frame_from: int = 8

## Repair effects (P281, `RepairFx`): what a `REPAIRED` record of a seen unit draws, by its
## repairer's type (`repair_looks`: `weld`, `drone` or `glow`; `repair_glow_blend` places a
## medic's tint on `glow_tints`). Pools of their own (puffs, puffs, drones); a burst that does
## not fit is dropped. A weld burst: `repair_weld_flashes` flashes over `repair_weld_ms`, each a
## warm halo and a white-blue core (diameters from x to y px, every other one dimmed to
## `repair_weld_dim`, moved up to `repair_weld_jitter_px`), and `repair_spark_count` JET streaks
## flying `repair_spark_fly_px` (east, up; at most 8). A glow is one halo. A drone flies out,
## hovers `repair_drone_hold_ms` after the last record and flies back, `*_lift_px` high, and
## works the unit with `repair_work_flashes` mint flickers per `repair_work_span_ms`. `reduced`:
## weld cores and the drone only.
@export var repair_looks: Dictionary[StringName, StringName] = {
	&"fossil_weld_shed": &"weld",
	&"renew_drone_dock": &"drone",
	&"fossil_patchers": &"glow",
	&"renew_menders": &"glow",
}
@export var repair_glow_blend: Dictionary[StringName, float] = {
	&"fossil_patchers": 0.0,
	&"renew_menders": 0.5,
}
@export var repair_weld_slots: int = 64
@export var repair_glow_slots: int = 32
@export var repair_drone_slots: int = 8
@export var repair_lift_px: float = 10.0
@export var repair_weld_ms: int = 600
@export var repair_weld_flashes: int = 4
@export var repair_weld_flash_ms: int = 120
@export var repair_weld_halo_px: Vector2 = Vector2(64.0, 28.0)
@export var repair_weld_halo_alpha: float = 1.0
@export var repair_weld_core_px: Vector2 = Vector2(28.0, 12.0)
@export var repair_weld_core_alpha: float = 1.0
@export var repair_weld_dim: float = 0.5
@export var repair_weld_jitter_px: float = 6.0
@export var repair_spark_count: Vector2i = Vector2i(5, 8)
@export var repair_spark_ms: int = 260
@export var repair_spark_grow: Vector2 = Vector2(1.1, 0.5)
@export var repair_spark_alpha: float = 1.0
@export var repair_spark_fly_px: Array[Vector2] = [
	Vector2(30.0, -18.0),
	Vector2(-28.0, -22.0),
	Vector2(46.0, 6.0),
	Vector2(-44.0, 4.0),
	Vector2(10.0, -42.0),
	Vector2(-12.0, -40.0),
	Vector2(38.0, 18.0),
	Vector2(-36.0, 16.0),
]
@export var repair_glow_ms: int = 1100
@export var repair_glow_px: Vector2 = Vector2(56.0, 92.0)
@export var repair_glow_alpha: float = 0.85
@export var repair_work_flashes: int = 4
@export var repair_work_span_ms: int = 1000
@export var repair_work_ms: int = 220
@export var repair_work_px: Vector2 = Vector2(60.0, 40.0)
@export var repair_work_alpha: float = 0.9
@export var repair_drone_out_ms: int = 600
@export var repair_drone_hold_ms: int = 1300
@export var repair_drone_back_ms: int = 600
@export var repair_drone_scale: float = 1.8
@export var repair_drone_dock_lift_px: float = 70.0
@export var repair_drone_lift_px: float = 66.0
@export var repair_drone_bob_px: float = 2.5
@export var repair_drone_bob_ms: int = 800
@export var repair_drone_fade_ms: int = 150
@export var repair_drone_frame_ms: int = 60
@export var repair_drone_shadow_alpha: float = 0.5
