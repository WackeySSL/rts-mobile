# Plan: landing on the pad (queue row 215)

Status: built, 2026-12-16. View and data only. Gate: Michael sees the look (a clip and two
stills: landed, taking off) before merge.

## Problem

A Skyhauler or a Ferrywing parked on its airfield still hovers at its `fly_px` (22 and 24 px at
zoom 1) and bobs, with its main rotor idling at `rotor_idle_rev_s` (0.7 rev/s, row 209). It never
sets down.

## What changes (view only, rule 1)

The sim is untouched. `RotorSpin.parked` (row 209) stays the trigger:
- a high-air craft (a LOW_AIR squad never lands);
- that did not move this tick;
- over the footprint of its own home airfield, once that field is built.

Each rig gets a `settle` value, 0 in the air and 1 on the pad, eased on match time (`LifeClock`),
so a paused match holds it and a replay is the same.

| Phase | Hull | Rotor |
|---|---|---|
| Landing (parked, `settle` < 1) | `settle` rises over `air_land_ms`; the lift eases from `fly_px` to the landed height (smoothstep) and the bob fades with it | full |
| Landed (`settle` 1) | at the landed height, no bob | spins down to 0 at the `rotor_spindown_ms` rate |
| Take-off (not parked, `settle` > 0) | climbs at once, on an ease-in curve over `air_takeoff_ms` | spins up beside it at the `rotor_takeoff_ms` rate (0 to full) |
| In the air (`settle` 0) | `fly_px` plus the bob, as today | full; `rotor_spinup_ms` and `rotor_spindown_ms` as today |

- **A new rig starts in its state:** parked means landed with the rotor still (a load, a craft
  that comes out of the fog, a fresh craft that spawns over its pad), otherwise flying at full.
- **A fall** starts from the drawn lift, which is low if the craft dies on its pad.
- The tap point, the pick lift and the health bar follow the drawn lift.
- **`rotor_idle_rev_s` goes.** No state idles any more. The blur disc's opacity becomes
  speed / full, so it is 0 when the rotor is still. The STYLE.md "Spinning rotors" entry is updated
  to match.

## The landed height

The hull frame is drawn with its model's z: a frame lifted 0 px puts the wheels or skids at their
model height above the ground point. The landed lift puts them on the pad top:

    land_px = (pad top z - lowest hull z) x 39.19 px a tile (Z_PX / 2, zoom 1)

| Craft | Lowest hull primitive | Home pad top | `air_land_px` |
|---|---|---|---|
| Skyhauler (`fossil_transport`) | wheels at 0.25 tile | Flight Yard pad 0.08 + 0.02 = 0.10 | about -6 px |
| Ferrywing (`renew_transport`) | skids at 0.277 tile (a rod's centre) | Glide Deck disc 0.15 + 0.02 = 0.17 | about -4 px |

These go in `data/life_settings.tres` as `air_land_px: Dictionary[StringName, float]`, keyed by
type id (rule 5). Only a listed type lands: the jets and the low-air squads keep their hover (built
differently from the draft, which had a default for every type). A test reads both model files and
holds each value to within 1 px of the formula. A captured airfield of the other
faction is rare, and the 3 px difference is accepted.

## The take-off (view only, the lead's change, 2026-12-16)

The sim moves an aircraft the tick its order arrives; it has no spool-up hold. The draft waited for
the rotor before the hull rose, so the craft slid along the deck (a first capture showed it), and a
helicopter skating on the pad reads as a bug. So the climb starts on the tick the sim moves the
craft, on an ease-in curve over `air_takeoff_ms` (400): the share of its hover is
`(1 - settle) ^ air_takeoff_curve` (1.4). The rotor spins up beside it, from 0 to full over
`rotor_takeoff_ms` (400), so it is near full by the time the climb shows. `test_air_landing.gd`
holds each craft at least 3 px above its pad (at zoom 1) by the time it has moved a quarter of a
pad at its data speed. A turn mid-way, landing to take-off or back, re-maps `settle` to the same
height on the other curve, so the hull never jumps.

**Open option: a real "rotor first" hold.** This would be a sim row. An idle aircraft on its pad
would keep its first N ticks of a move order (a `takeoff_ticks` in its UnitDef), and the view would
spin up in that window. It costs a sim rule in `Air` and `Movement`, its tests, a replay and
determinism check, and an AI timing review, and it delays every aircraft order by N ticks. Only if
Michael asks for it after the clip.

## Data (`LifeSettings`, `data/life_settings.tres`)

| Field | Value | Meaning |
|---|---|---|
| `air_land_ms` | 900 | from the hover to the pad |
| `air_takeoff_ms` | 400 | from the pad to the hover, from the tick it moves |
| `air_takeoff_curve` | 1.4 | the ease-in power of the climb |
| `air_land_px` | {fossil_transport: -6, renew_transport: -4} | the landed lift, px at zoom 1 |
| `rotor_takeoff_ms` | 400 | 0 to full on a take-off, beside the climb |
| `rotor_idle_rev_s` | removed | |

## Tests (`tests/view/test_air_landing.gd`, new)

- A parked craft descends over `air_land_ms` to its `air_land_px`, then its rotor spins down to 0.
- It does not bob once landed.
- Taking off, the hull climbs from the first moved tick, rising every frame, while the rotor
  spins up at the take-off rate; each craft is 3 px or more off the deck by a quarter pad.
- A turn mid-way never makes the hull jump.
- A LOW_AIR squad never settles.
- A new rig over its pad starts landed and still; one in the air starts at full.
- Frozen match time holds `settle`.
- A fall from the pad starts at the landed lift.
- The tap point and the health bar follow the drawn lift.
- `air_land_px` matches the models.
- Frames allocate nothing.

`test_air_rotors.gd`'s idle cases move to the new rule. `test_life_settings.gd` lists the new
fields.

## Size

About 80 lines in `AirLayer` and `RotorSpin`, plus data and tests. One PR.
