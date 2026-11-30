# ADR 0062: The radar needs a working radar building, and the satellite is researched

**In short, for Michael:** the round radar and the full map now work only while you own a finished
Signal Mast (Ironward) or Relay Post (Facet) and have enough power. At the start of a match, after
your last radar building is lost, or while you are on low power, the round radar stays where it
is but shows a dark face with a sign that says why: a grey mast (no radar building), the red
low-power sign (not enough power), or the amber switched-off sign with a ring that runs down (a
Dusk Array blackout, as today). Tapping it opens nothing. The satellite no longer comes free with
the Skyrig or the Zenith: you buy it on the Research tab of your Draft Shop or Lens Works, next to
the bomber upgrades, and only while you own a finished space centre. When the research is done,
the space centre starts its 3-minute charge, and then the satellite works exactly as today. The
research is yours for the rest of the match: if the space centre falls, the map closes again, and
a new space centre charges and can fire again without a second research. Starting price: 1 500
credits and 60 seconds of research. The computer on Normal and Hard researches and fires it too;
Easy never builds a space centre. You chose the details on 2026-11-30: yes to every
recommendation (Michael's answers, below).

Status: **accepted**, 2026-11-30 (row P840; proposed the same day). Written by the architect on
branch `claude/plan-radar-satellite` (base `main` at d44c07ca, `main` merged in at 77169ab8). Plan:
`docs/plans/2026-11-30-radar-and-satellite.md` (rows P840 to P849). Michael's two decisions (below)
are final, and his answers of 2026-11-30 settle the seven questions at the end.

Supersedes, by dated notes in P840 (the accepted texts stay as written; line numbers as they
are after those notes):
- ADR 0023 §8 ("Radar building | 3, as a tech gate only | ... a radar that unlocks the minimap is
  C&C's", line 769) and §13 ("Radar unlocks the minimap | ... not taken: radar is a tech gate, the
  minimap is always on", line 1003; line 991 at d44c07ca).
- ADR 0025 §7 "Never offline" (lines 676-681), its 2026-11-23 note (lines 692-699), question 5's
  answer and its note (lines 1306-1313), and the §16 line "no ONLINE/OFFLINE status beside RADAR
  (the radar is never offline, §7)" (line 1081; the ban on the words stays, the reason changes).
  The §7 note also covers the same answer in the answers list (line 140) and §15's table row
  (line 1035).
- ADR 0047 §3's rule sentence "A player with no radar building has a working radar scope ... Low
  power never darkens it" (lines 149-150). The rest of §3 (the `radar` flag, `Radar.gd`, the
  snapshot capture, no hash) stays and is extended here.
- ADR 0036 §11's first bullet ("The space centre charges like the other strike buildings:
  `charge_ticks` from completion", line 626) and §10's "Research" bullet for the new upgrade kind.
- `touch-ui-rules` (`.claude/skills/touch-ui-rules/SKILL.md:234-235`, "the scope is never
  offline"): replaced in P840 by the plan's text (Michael's yes to question 6).

## Michael's decisions (2026-11-30, relayed by the lead, final)
- **A. Radar map.** The radar map (the scope, the full map) is available only while the player owns
  at least one completed, powered radar building (Ironward's Signal Mast, Facet's Relay Post). It
  goes when the last one is lost, and also when power is low (Michael's choice). A Dusk Array
  blackout on the mast already darkens the radar (GDD "Superweapons"); that is folded into the
  same rule.
- **B. Satellite.** It no longer comes with the space centre (Skyrig, Zenith). It is a research
  item in the engineering centre's Research tab (Draft Shop, Lens Works, next to the bomber
  upgrades) and needs a standing space centre. Once researched it works as today: it charges, then
  the fog lifts until the space centre falls. Cost and time live in data. The architect proposes
  the values and the rule for a lost and rebuilt space centre.

## Michael's answers (2026-11-30)
Relayed by the lead, in Danish: "Ja til anbefalingerne" (yes to the recommendations), for all
seven questions at the end of this ADR.
1. **A.** While the radar is off, the scope stays in its corner as a dark disc with a sign (§3).
2. **A.** The space centre's charge starts when the satellite research is done (§5).
3. **A.** An unresearched Skyrig or Zenith shows no strike button (§5).
4. **Yes.** He accepts that the rule is the same as Command & Conquer's radar rule, knowing that,
   with our own buildings and signs and no words or sounds for it (§13).
5. **A.** A tap on the dark scope gives a nudge only, whatever the reason (§3).
6. **Yes.** The plan's `touch-ui-rules` text replaces the "never offline" lines (P840).
7. **Yes.** Survey Eye and Sunward start at 1 500 credits and 900 ticks (60 s) (§7); the balance
   run tunes them (P849).

Rows P842, P845 and P846 are built as written (answers 1, 2 and 3 A). Row P840 records the answers
and the dated notes in ADR 0023, 0025, 0036 and 0047, the GDD, the ROADMAP, the air and missions
plans and `touch-ui-rules`.

## Context (main at d44c07ca)
**The radar today.**
- `game/sim/Radar.gd:3-9`: the dark rule is derived, never stored or hashed. A player is dark only
  when it owns a complete radar (`type_radar`, `build_left` 0) and every one of them is blacked out
  (`offline_until` above the stamp). "No radar building means never dark (the minimap needs
  none), low power and a site change nothing" (`Radar.gd:6-7`).
- `game/core/MatchSnapshot.gd:291-297` and `:662-671`: `type_radar`, and per player `radar_dark`
  and `radar_dark_until`, filled by `_capture_radar` once per capture (on the worker, after the
  step) into arrays sized once and written in place.
- `game/ui/RadarScope.gd:12-16`, `:182-186`, `:200-227`: while `radar_dark` is set the scope shows
  the dark face (panel disc, `glyph_offline.svg`, the amber ring draining to `radar_dark_until`),
  a tap only nudges, and an open full map folds with its hold cancelled.
- `game/ui/RadarMap.gd:6-7`: "The head says no ONLINE: the radar is never offline here."
- `game/ui/AttackCues.gd:11-14`, `:120`, `:145-146`: a blackout cue is the toast alone while dark.
- `game/ui/HudCorners.gd:27`, `:157`, `:160`, `:281`, `:318`: the scope's 56 dp rect is fixed in
  both orientations, and the pill, the toast and the full map are placed from it.
- `data/units/fossil_radar.tres` and `renew_radar.tres`: `radar = true`, cost 800, power -30,
  requires the refinery. The frozen arena copies (`data/dev/arena/units/*_radar.tres`) carry no
  `radar` flag (ADR 0047 §3).
- Power is per player, not per building: `Power.is_low` is `power_used > power_made`
  (`game/sim/Power.gd:23-26`, `:79`); a blacked-out or unfinished building counts neither output
  nor use (`Power.gd:12-18`). So "powered" can only mean: the building is complete and not blacked
  out, and its owner is not on low power.
- The AI never reads the radar. `PlayerView` gives it the rows its fog shows (`PlayerView.gd:9-13`),
  and the full map draws only that same fog picture (ADR 0025 §7, "the fog, own and seen enemy
  rows"). The radar is a view of knowledge the player already has, not knowledge.

**The satellite and research today.**
- The space centre is strike kind 3 (`data/units/fossil_space.tres`: cost 2 000, 600 build ticks,
  power -60, requires the radar, `charge_ticks` 2 700). It charges from completion
  (`Strike.gd:10-16`, `start_charge` at `:118-123`, called by `Buildings.add:117` and
  `Production.gd:382`). A SUPERWEAPON on it (`Strike.gd:135-153`, `_sweep` at `:171-180`) is
  taken while no sweep stands and the player is not on low power; `Reveal.run` (`Reveal.gd:39-60`)
  keeps it on, paused or off until the building is gone.
- Research items are queue-only types made from an `UpgradeDef` (`game/sim/defs/UpgradeDef.gd`;
  `WorldLoad._upgrade_for`, `WorldLoad.gd:271-301`), appended after every unit type of every listed
  faction (`WorldLoad.gd:83-87`). QUEUE needs a producer of the RESEARCH tab (the engineering
  centre) and a complete row of the item's `requires`, checked only at QUEUE time
  (`Production.gd:116-142`). `Production.run` advances the head while its producer stands and is
  online (`Production.gd:89-91`) and calls `Upgrades.finish` (`Production.gd:96-98`), which sets
  the player's bit (`Upgrades.gd:94-98`). No code clears a bit: the only writes are `finish` and the
  sizing in `WorldLoad.gd:545`. ADR 0036 §10: "Losing the engineering centre keeps finished
  research." A done item is refused again (`Upgrades.queue_refused`, `Upgrades.gd:80-90`). So the
  upgrades are once per match, and kept.
- The four upgrades cost 800 and take 1 350 ticks (`data/upgrades/heavy_bombs.tres`, GDD:273).
- `UpgradeDef.Stat` has DAMAGE_DEALT, DAMAGE_TAKEN, AMMO (`UpgradeDef.gd:7`); `Upgrades.rebuild`
  turns them into derived modifier tables (`Upgrades.gd:27-57`).

**The AI today.**
- It researches through `AiProduction._queue_research` (`AiProduction.gd:339-357`): the next item
  in data order whose upgrade changes a type it owns a complete row of (`_changes_owned`,
  `:359-365`; sites are skipped at `:279-280`), one at a time, above `research_floor` (Easy 0,
  Normal 400, Hard 250 in `data/ai/difficulty/*.tres`).
- **No AI fires the sweep.** The only SUPERWEAPON sender is `AiStrikes.gd:121`, bound to the def's
  `strike_type` (the Deep Bore or the Dusk Array, `AiStrikes.gd:3-5`, `:101-104`,
  `OpponentDef.gd:29`). GDD:143 says Normal and Hard fire it; air plan row P252 was meant to, and
  no branch carries it. The space centre is only a tech step (`AiEconomy.gd:32-33`, `:199-210`).
- Easy's order (`data/ai/build_orders/fossil_weak.tres:9`, `renew_weak.tres`) has no radar, no
  engineering centre and no space centre.

**The lessons today.** Basics (`data/tutorial/basics.tres`) taps the scope in its fourth beat
(`radar`, `:40-49`, opening RADAR) and mentions the full map in `across` and `incoming`
(`data/tutorial/text_en.tres:82`, `:89`, `:100`). Its scenario gives player 1 a headquarters, a
refinery, a tanker and four squads (`data/scenarios/tutorial_basics.tres:21-43`): no radar and on
purpose on low power (+20 made, 30 used), which the `low-power` beat then teaches. Under rule A the
scope would be dark at the `radar` beat and the lesson could not go on. Strikes
(`data/tutorial/strikes.tres:61-100`) fires the Skyrig's sweep (`sat`, `sat-fire`); its scenario
has a Signal Mast and enough power (made 220, used 200) and starts the Skyrig part-charged
(`tutorial_strikes.tres:84-87`). Air and Support have a Signal Mast and enough power (made 320,
used 180 and 140).

## Decision

### 1. The radar rule (decision A)
Player p's radar works at stamp s when all three hold:
1. p owns a complete radar building: `type_radar` 1 and `build_left` 0 (a site, a cancelled or a
   sold row is none);
2. at least one of them is online: `offline_until <= s`;
3. p is not on low power: `Power.is_low(world, p)` is false, on the totals the last step left (the
   ones `Reveal.run` and `Combat.fire` read).

Otherwise the radar is **off**, for one reason, in this order:
- `NONE`: no complete radar building (rule 1 fails);
- `LOW_POWER`: rule 3 fails;
- `BLACKOUT`: every complete radar building is blacked out (rule 2 fails).

`radar_dark_until` keeps ADR 0047's meaning: the lowest `offline_until` of p's complete radars
when all of them are blacked out, else 0. It is independent of the reason, so a player both
blacked out and low on power shows the low-power sign and the draining ring.

**Data gate.** The rule needs a building that exists. A World whose type tables hold no type with
`type_radar` 1 keeps the radar always on, as today. That covers the frozen perf arenas (their radar
copies have no flag), `controls_test.tres` (the main scene's default, no factions) and the
hand-built test worlds; every skirmish, lesson and mission lists its factions and so their radar
buildings. No rule int is added, so no `defs_hash` moves (a new rule entry would move every pin,
the frozen arena's too).

### 2. Where the radar state lives: derived in the sim, captured into the snapshot
**Recommendation:** `game/sim/Radar.gd` computes it (pure statics, integers, one pass over
`building_rows`, no allocation), and `MatchSnapshot._capture_radar` captures it per publish into a
new per-player `radar_state` array (0 ON, 1 NONE, 2 LOW_POWER, 3 BLACKOUT) beside
`radar_dark_until`. `radar_dark` is replaced by `radar_state` (P842). It is not stored in the
World, not hashed and not in `PlayerView`.

Why:
- **The data already flows.** `_capture_radar` runs per capture on the worker
  (`MatchSnapshot.gd:662-671`), and the scope and the cues read it (`RadarScope.gd:200-227`,
  `AttackCues.gd:145-146`). The change widens one derived rule and one array.
- **The AI's knowledge does not change.** The full map draws the player's own fog and nothing
  else; the AI reads the same fog through `PlayerView` and has no map to lose. A `PlayerView`
  field would be unused and copied every think. If a later AI or mission reader needs it, it is a
  one-line derived field then.
- **Replays and resume.** It is a function of hashed columns (`owner`, `type_index`, `build_left`,
  `offline_until`) and of power totals derived from them, so a replayed log (ADR 0042's resume
  too) gives the same radar on every tick. No Command.
- **Determinism and proof.** In `game/sim` it is tested headless next to `Power` and `Strike`
  (`tests/sim/test_radar_dark.gd`), and the view cannot drift from `Power.is_low`.
- **Golden hashes.** No World column, no `STATE_FORMAT` change, no state golden and no `defs_hash`
  pin moves. ADR 0047 §3 rejected a hashed column for the same reason.

Rejected:
- **View-only** (`game/ui` derives it from snapshot columns): the low-power and completeness rules
  would be copied out of the sim, untested there, and could disagree with what the sim does with
  power.
- **A hashed per-player column**: `STATE_FORMAT` 9 and a re-pin of every state golden for state that
  follows from columns already hashed.

### 3. What the scope and the full map show while the radar is off
Touch rules (`touch-ui-rules`, ADR 0015): nothing moves and no new target appears.
- **The scope keeps its 56 dp disc in its corner,** in both orientations and inside the safe area
  (`HudCorners.place`, `SafeAreaMargin`). The pill, the toast and the full map are placed from that
  rect (`HudCorners.gd:157-160`, `:281`, `:318`), so hiding the scope would move them every time a
  mast is built, lost or the power dips. Michael's "disappears" is read as: the map's picture
  goes; the disc stays as a dark face (question 1).
- **The face** is ADR 0047's: the panel's dark disc, a 28 dp sign at its middle, no word, noise,
  static or sound (ADR 0025 §16, ADR 0047 §8, §11). The sign is the reason, so colour is never the
  only cue:
  - NONE: a new grey mast outline, `glyph_no_radar.svg` (hand-drawn SVG in this repository, row
    P844);
  - LOW_POWER: the existing `glyph_low_power.svg` in the danger colour (the pill's and the strike
    button's sign);
  - BLACKOUT: today's `glyph_offline.svg` (amber).
  The amber ring drains to `radar_dark_until` whenever that is above the stamp, whatever the sign.
- **A tap** on the dark scope nudges it (`RadarScope.nudge`) and opens nothing (question 5 asks
  whether NONE should open the build drawer instead). The disc is the whole 56 dp target, above the
  48 dp floor.
- **The full map** cannot open. One that is open when the radar goes off folds, a hold-to-send on
  it is cancelled (`RadarScope.gd:222-225`), and the pin stays set (`HudState.pinned`), so a pinned
  map opens again on the next tap once the radar works. While the radar is off there is no rim
  wedge and no full-map ping; the attack toast always shows (`AttackCues`, ADR 0025 §8).
- **The minimap picture keeps painting** from the fog's dirty lists (`Minimap`, ADR 0047 §8), so it
  is current the moment the radar works.
- **The economy card** on low power adds a third line to `LOW_TEXT` (`EconomyCard.gd:22-24`): "The
  radar is dark." P842 checks that the card's tallest case still fits the shortest screen.
- **Missions** (ADR 0056, `docs/adr/0056-missions.md:600`, `:608`): an objective's outline and
  the extraction flare are drawn on the radar only while it works; on the ground they always
  show. Mission maps that rely on them give the player a radar building (a dated note in the
  missions plan, P840).

### 4. Tutorial and Guide
- **Basics** (P843, then P842): its scenario gets a complete Signal Mast for player 1. Power stays
  low at the start (+20 made, 60 used), so the `low-power` beat still teaches it. The `radar` beat
  moves after `close` (the power plant is placed complete from the queue, power +60, so the radar
  works) and before `field`. It takes over `camera-hold-full-map` from `across`, whose text drops
  the full-map sentence. Once P842 makes the rule live, the `low-power` beat's text says the radar
  is dark too and covers the new row `camera-radar-offline`, and the `radar` beat's text says the
  power brought it back.
- **Strikes** (P846): the scenario grants the satellite to player 1 at setup (a new
  `ScenarioDef.researched` list), so the Skyrig charges and the lesson plays as today. The `sat`
  beat's text adds where the satellite is researched in a match and covers the new row
  `superweapon-satellite-research`.
- **Air and Support**: have a Signal Mast and enough power; the radar works throughout.
- **The Guide** (ADR 0048) docks its card "under the credits and the radar"; the scope does not
  move, so nothing changes. `CoachMark`, `GuideDock`, `GuideLookup` and `GuideTab` name
  `RadarScope` only as an anchor.

### 5. The satellite as research (decision B)
- **Data.** `UpgradeDef.Stat` gains `SATELLITE = 3`. Two new `UpgradeDef`s carry the satellites'
  names from the GDD table (GDD:247): `survey_eye` ("Survey Eye", Ironward) and `sunward`
  ("Sunward", Facet). Each has `requires` = its faction's space centre, `applies_to` = that space
  centre, `value` 100 (unused), the cost and time of §7, and is appended last to its faction's
  `upgrades` (`data/factions/fossil.tres:40`, `renew.tres`), so the bomber upgrades keep their
  indexes within a faction.
- **Queue.** Unchanged code: the producer is the RESEARCH tab's (the engineering centre) and
  `requires` is the space centre, both checked at QUEUE (`Production.gd:127-137`). So the card is
  locked until both stand, and the drawer's existing band names the missing building.
- **The gate.** One pure rule in `Upgrades`, on arrays so the sim, the snapshot and `PlayerView`
  share it: a REVEAL building of type T is locked for p when some SATELLITE upgrade lists T and p
  has none of those bits. `Strike.apply_superweapon` drops a SUPERWEAPON on a locked REVEAL row,
  before `_sweep`. A World whose data has no SATELLITE upgrade (the frozen arena, hand-built rigs)
  is never locked, so it plays as today.
- **The charge starts when the research is done.** `Upgrades.finish` for a SATELLITE upgrade calls
  `Strike.start_charge` on each of p's complete rows of the listed types (one pass over
  `building_rows`, once per player per match). A space centre finished after the research charges
  from its completion as today. This is Michael's "once researched ... it charges, then the fog
  lifts", and it makes the research time count (question 2 gives the other reading).
- **Low power and blackouts** act on the research as on every queue (slower on low power, paused
  while the engineering centre is blacked out or gone) and on the sweep as today (§11 of ADR 0036).
- **The strike button** (`StrikeAim`, `game/input`): a locked REVEAL row is no strike building for
  it, so an unresearched space centre shows no button (or leaves it to a Deep Bore or Dusk Array);
  after the research the button appears with its charge ring (question 3).
- **Scenario grant.** `ScenarioDef.researched`: a list of (player, `UpgradeDef`) set after
  `prepare()` and followed by `Upgrades.rebuild`; it does not restart any charge. Used by
  `tutorial_strikes.tres` and `dev_sweep.tres` (the sweep replay fixture, `test_replay_sweep.gd`).
- **Kernels.** None. The gate is read in COMMANDS and PRODUCTION, both GDScript-only, which is ADR
  0036 §10's rule for upgrades.

### 6. A lost and rebuilt space centre: the research is kept
The satellite research is kept for the rest of the match, like every upgrade:
- the code never clears an upgrade bit (§Context), and ADR 0036 §10 keeps finished research when
  the engineering centre falls; a second rule for one upgrade would surprise the player;
- losing the space centre already ends the sweep (`Reveal.run`, `Reveal.gd:50-51`) and costs 2 000
  credits, 40 s of building and a new 3-minute charge; making the player buy the research again
  would punish the same loss twice;
- "once per match and gone" would leave a rebuilt space centre without its only use.

So:
- a rebuilt space centre charges from its completion and can fire again; the card shows "Done";
- a space centre lost while the research runs does not stop it (the requirement is checked at QUEUE
  only, `Production.gd:136`), and the next space centre charges on completion;
- an engineering centre lost mid-research pauses it (no producer, `Production.gd:89-91`), as
  for the bomber upgrades.

### 7. Starting values (data, for the balance run)
| Value | Ironward (`survey_eye`) | Facet (`sunward`) | Reason |
| --- | --- | --- | --- |
| `cost` | 1 500 | 1 500 | Above a bomber upgrade (800): it serves the whole map for the rest of the match, not one unit type. Below the space centre (2 000), so the building stays the bigger bet and losing it costs more than the research. The satellite's total rises from 2 000 to 3 500, above a superweapon's 2 500 for a permanent effect. |
| `research_ticks` | 900 (60 s) | 900 (60 s) | Shorter than the upgrades' 1 350 because the 2 700-tick charge follows. From the space centre's completion to the first sweep: 4:00 instead of 3:00, still under the Deep Bore's and Dusk Array's 5-minute charge (4 500), and inside the GDD's 8-10 minute median match for a player who goes for it. |

Equal for both factions, as the upgrades are a pair of equals (GDD:273-274). `charge_ticks` stays
2 700. P849's balance run in GitHub Actions tunes both.

### 8. The AI
- **Research** follows from the data with today's code: `applies_to` names the space centre, so
  `_changes_owned` is true once the AI owns a complete one, and `type_requires` is the same row.
  Normal (floor 400) and Hard (250) research it, last in data order, after any bomber upgrade they
  own bombers for. Easy has no engineering centre and no space centre, so it never does.
- **Firing** is new (P848, taking over P252's first clause; P252 keeps the staging shift and the
  targeting of an enemy space centre). `AiStrikes` sends one SUPERWEAPON for its lowest own REVEAL
  building that is complete, unlocked (§5), charged and online, while its own sweep is off
  (`reveal_state` 0) and it is not on low power: the same checks the sim makes. A new
  `AiDifficultyDef.uses_sweep` (default 0, so the frozen `perf_ai` files play as before; Normal and
  Hard 1, Easy 0). At most one SUPERWEAPON per think: the strike first, the sweep at a later think.
- **The radar** changes nothing for the AI (§2). ADR 0047 answer 4 A (no AI handicap) stands.
- `PlayerView` gains `upgrade_stat` (public rules data, copied like the other upgrade tables), so
  the AI can tell a satellite item from a bomber upgrade.

### 9. Determinism, hashes, replay, `STATE_FORMAT`
- **No new Command.** Research is QUEUE, firing is SUPERWEAPON.
- **No new World column.** `STATE_FORMAT` stays as it is (8 at d44c07ca, 10 on `main` at
  77169ab8 after the missions and exit rows); `KNOWN_FORMATS` unchanged.
- **Radar (P841, P842):** derived; no state or `defs_hash` change.
- **Basics (P843):** a new row in the lesson's scenario moves its state, so the basics run golden
  (`tests/ui/tutorial/test_guide_view_only.gd:47-51`) and its `REST` and `ROWS` digests
  (`tests/sim/test_relief_flat_maps.gd:29` and `:40`; ROWS came with P791) re-pin under exception
  33 (plan).
- **Satellite code (P845):** dormant until data uses SATELLITE; no golden moves.
- **Satellite data (P846):** two upgrade ids and two research types join the real factions'
  tables, so `defs_hash` moves for every match on real data. Saves and replays from an older build
  are refused by the existing `defs_hash` check, as after any data change. The second listed
  faction's research types and upgrade bits shift by one (the first faction's satellite item is
  registered before them, `WorldLoad.gd:83-87`), so the state hash moves in every match where that
  faction researches, and the AI's spending moves smoke trajectories. Unit type indexes do not
  shift (research types come after every unit type). Frozen arena pins do not move: its factions
  hold no satellite.
- **AI (P848):** the sweep fires in Normal and Hard runs, so smoke hashes and AI baselines move
  (printed in the PR, baselines re-run in Actions).

### 10. Cost (150 units at 60 fps)
- Sim: `Radar.state` replaces two passes per player per capture by one (on the worker, 15 Hz); the
  gate is read on SUPERWEAPON only; the charge restart is one pass over `building_rows` once per
  player per match. No allocation.
- View: the face's three textures are preloaded; `_poll_dark` already reads two ints a frame; the
  face is redrawn only when the reason or the ring's step changes. No draw call is added at rest
  (the face draws fewer items than the crop).
- AI: one pass over the own building list per think while `uses_sweep` is on.

### 11. HOW_TO_PLAY rows (ids per CLAUDE.md; each lands with the row that makes it true)
| Id | New or changed | Row | Teach |
| --- | --- | --- | --- |
| `camera-radar` | changed: needs a finished radar building and enough power | P842 | yes |
| `camera-radar-offline` | new: the dark face, its three signs, tap does nothing, full map folds | P842 | yes (Basics `low-power`) |
| `camera-hold-full-map` | changed: only while the radar works | P842 | yes |
| `superweapon-blackout-radar` | changed: drop "If you own no radar building, the radar is never dark" | P842 | |
| `the-screen-in-battle-low-power` | changed: the radar goes dark too | P842 | yes |
| `the-screen-in-battle-economy-card` | changed: the card's third low-power line | P842 | |
| `superweapon-satellite-research` | new: buy Survey Eye or Sunward on the Research tab; needs a space centre; then the charge starts; kept for the match | P846 | yes (Strikes `sat`) |
| `superweapon-own-satellite` | changed: the charge fills from the research's end (or the building's completion if already researched) | P846 | yes |
| `build-menu-research` | changed: the satellite card and its space-centre band | P846 | |
| `superweapon-computer-satellite` | new: Normal and Hard research and fire it; Easy builds none | P848 | |

Each new row gets its help text in `data/help/how_to_play.tres` in the same PR.

### 12. GDD edits (P840, applied on acceptance)
The GDD line numbers below are those of the tree before the edits (main 77169ab8).
- Economy (GDD:41): low power also darkens the radar.
- Buildings (GDD:58): the radar's purpose becomes "the radar map, artillery and the superweapon".
- Superweapons (GDD:116-119): the blackout sentence becomes one case of the radar rule.
- AI difficulty (GDD:143): Normal and Hard research the satellite before they fire it.
- Air and tech (GDD:229-235, 246-247, 258, 268-274): the engineering centre researches the
  satellite too; the space centre charges once the satellite is researched; the satellites join
  the upgrade list; a dated note with §7's starting values.

### 13. Legal screen
CLAUDE.md's hard rule bans names, units, factions, art, audio, music and UI look from other games.
A radar building that switches the minimap on, and low power that switches it off, is a game
rule, not any of those, but it is Command & Conquer's (Tiberian Dawn's Communications Center, Red
Alert's Radar Dome). ADR 0023 §13 and ADR 0025 question 5 kept away from it for that reason, and
Michael now chooses it (question 4 asks him to confirm, knowing that). What stays our own:
- the buildings are a mast and a relay post, never a dome (ADR 0023 §13);
- no "radar online" / "radar offline" words, voice line or announcer (ADR 0025 §16, ADR 0057
  scope);
- no static, noise or boot-up animation when it comes on (ADR 0047 §8);
- the round scope, its signs and its ring are drawn in this repository.
Phase 7's trademark and look review checks it again.

## Consequences
- Every match starts with a dark scope until a radar building stands; the full map is a reward of
  the tech path. Players who navigate by the map must build the mast first.
- Low power now costs the map too, which makes power a sharper choice. The Dusk Array's reach grows
  a little: a blackout on power plants can darken the victim's radar through low power.
- The AI does not feel the radar (no camera); the human pays an attention cost the AI does not
  pay. Accepted as in ADR 0047 answer 4 A.
- The satellite costs 1 500 more and comes about a minute later. The AI pays the same.
- UI suites that open the full map on a real skirmish need a radar building in their fixture
  (P842 lists them); rigs on frozen or factionless data are unaffected.
- One more research card on each Research tab; two item icons (P847).

## Alternatives considered
- **Hide the scope while off:** moves the pill, the toast and the map whenever the radar flips;
  question 1.
- **View-only radar state; a hashed column:** §2.
- **A rule int to switch the radar rule on:** moves every `defs_hash` pin, the frozen arena's too;
  the data gate (§1) needs none.
- **Charge from completion, research only unlocks the button:** the research then hides under the
  charge (60 s inside 180 s) and the button would show a ring for a centre that cannot fire;
  question 2.
- **Research lost with the space centre, or once per match:** §6.
- **A `BuildingDef.needs_research` field instead of a new Stat:** a new type table moves the frozen
  arena's `defs_hash`; the Stat reuses the upgrade tables.

## Questions for Michael (answered 2026-11-30: yes to every recommendation)
1. **The scope while the radar is off.** A: it stays as a dark disc with a sign (no layout change).
   B: it disappears and the corner is empty. Recommended: A. **Answered A.**
2. **When the satellite charges.** A: the 3-minute charge starts when the research is done (first
   sweep 4 minutes after the space centre at the earliest). B: it charges from the building's
   completion as today and the research only unlocks the button. Recommended: A. **Answered A.**
3. **The strike button before the research.** A: an unresearched Skyrig or Zenith shows no button.
   B: it shows the button locked, with "Research" at its foot. Recommended: A. **Answered A.**
4. **Legal awareness (§13).** You accept that this rule is the same as Command & Conquer's radar
   rule, with our own buildings, signs and no words or sounds. Yes / no. **Answered yes.**
5. **A tap on the scope with no radar building.** A: a nudge only, as today. B: it opens the build
   drawer on the Structures tab. Recommended: A (the lesson teaches it; B adds a second meaning to
   one control). **Answered A.**
6. **The `touch-ui-rules` text** in the plan's last section. Yes / no. **Answered yes.**
7. **Starting values** 1 500 credits and 60 s (§7), tuned by the balance run. Yes / other values.
   **Answered yes.**
