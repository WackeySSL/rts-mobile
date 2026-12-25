# Game design document: rts-mobile (MVP)

Store title: "Treadline: Offline RTS" (ADR 0006; trademark search in Phase 7). Codename: rts-mobile.

## Pitch
A classic base-building RTS rebuilt for the phone: build a base, harvest oil and gas, and
out-produce and out-manoeuvre one computer opponent in an 8-10 minute match. Free, playable offline,
funded by optional rewarded ads and capped post-match interstitials.

## Audience and platforms
- Adults 20+ who played PC strategy games, and newcomers who want short, readable strategy.
- Android first, iOS later. Landscape and portrait: the phone's sensor picks the orientation, also during a match
  (Michael, 2026-10-19; ADR 0015).
- English at launch; all strings in translation files from day one so Danish and German can follow.

## Pillars
1. Readable at a glance on a 6-inch screen.
2. Controls that feel natural with two thumbs.
3. Short matches with a clear arc: expand, build up, push.
4. Fair: the AI plays by the same rules and has no map vision it has not scouted.

## Match setup (MVP)
- 1 vs 1 against the AI on Easy, Normal or Hard.
- Two original factions, both playable, each with its own buildings, units and superweapon
  (ADR 0023): the **Ironward**, an oil and gas bloc (concrete, riveted steel, olive vehicles,
  gas spheres, flare stacks, pumpjacks; heavy, robust, slow), and the **Facet**, a
  green-energy alliance (white ceramic, glass, wind turbines, solar panels, blue-grey vehicles;
  fast, precise, fragile). Invented energy blocs with original lore: no geography, no flags, stars
  or real insignia, no link to existing franchises. Mirror matches are allowed.
- Team colours: eight three-tone colours. By default each player takes its side's colour, which
  is also its HUD's accent: Ironward orange, Facet cyan; in a mirror match player 2
  takes the other one (ADR 0025, Michael's answer 7 of 2026-11-02).
- Start: one Headquarters, 2 000 credits and 2 rifle squads of the player's faction.
- Victory: the enemy has no Headquarters, no production building and no HQ vehicle left.
- Target: median match length 8-10 minutes, checked by the balance harness.

## Economy
- Oil and gas fields regrow slowly (1 unit per field cell per 10 seconds, capped); a field shows
  full, half or dry. Oil and gas pay the same.
- Ironward's tankers take oil and gas, Facet's take lithium brine (ADR 0061). When the two meet,
  each field is one side's whole, the side whose base is nearer: oil or gas throughout, or brine
  throughout, and a side's tankers take only its own fields. Fields of the two kinds keep at least
  6 empty tiles between them (`ore_kind_gap_tiles`). In a match of one faction every field is that
  faction's kind (Michael, 2026-12-01; ADR 0061 section 2 as amended).
- A tanker carries 500 credits per trip; every refinery comes with one free tanker.
- Buildings produce or consume power. Low power: production at 50% speed, defences offline, and
  the radar dark (Michael, 2026-11-30; ADR 0062).
- No pumps, captured derricks or pipelines in the MVP.

## Buildings (MVP)
Each faction builds its own eight; every footprint is square. Phase 4b adds five more per
faction (13 in all): see "Air, anti-air, engineering centre, space centre" and "Ground support".
Structures are ordered in the build drawer, built in the queue and placed when they are ready
(ADR 0017, ADR 0019). ADR 0026's place-first path (a site that rises on the spot, 75 % refund on
cancel) is in the sim but not used (Michael, 2026-11-05).

| Role | Ironward | Facet | Size | Cost | Power | Requires | Purpose |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Headquarters | Rigworks | Grid Hub | 3x3 | - | +20 | - | Builds structures |
| Power | Turbine Hall | Wind Park | 2x2 | 300 (Wind Park 250) | +100 (Wind Park +80) | Headquarters | Power |
| Refinery | Oil Works | Salt Hall | 3x3 | 1 400 | -30 | Power | Drop-off for its side's tankers (oil or brine), includes 1 tanker |
| Barracks | Bunkhouse | Crew Hall | 2x2 | 400 | -20 | Refinery | Infantry |
| Vehicle factory | Heavy Yard | Motor Hall | 3x3 | 1 800 | -40 | Refinery | Vehicles |
| Radar | Signal Mast | Relay Post | 2x2 | 800 | -30 | Refinery | The radar map; unlocks artillery and the superweapon |
| Defence | Redoubt | Rail Battery | 1x1 | 600 | -20 | Barracks | Redoubt against infantry, Rail Battery against vehicles |
| Superweapon | Deep Bore | Dusk Array | 3x3 | 2 500 | -60 | Radar | See "Superweapons" |

The start of the chain is Headquarters, then power, then the refinery, then the rest (Michael,
2026-12-16, row 245): the barracks needs the refinery, not only the power plant, so a new base
cannot spend its start credits on power and a barracks and be left short of its first refinery
(2 000 − 300 − 400 = 1 300 < 1 400).

The radar map (the round scope and the full map) works only while you own a finished radar
building that is not blacked out and you are not on low power (Michael, 2026-11-30; ADR 0062).
Otherwise the scope stays in its corner as a dark disc with a sign that says why (no radar
building, low power, blacked out); a tap on it opens nothing. A match starts with the scope dark
until the first radar building stands.

More than one Headquarters is allowed: an HQ vehicle, built at the vehicle factory, deploys into an
extra Rigworks or Grid Hub on any free spot, with no build reach needed. Every Headquarters extends
the build reach (ADR 0063).

## Units (MVP)
Starting points for balance runs; the real numbers live in `data/*.tres`. Phase 4b adds seven
more per faction (13 in all) in the two sections named above, and ADR 0063 the HQ vehicle (14).

| Role | Ironward | Facet | Cost | HP | Speed (tiles/s) | Range (tiles) | Strong against | Weak against |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Rifle squad | Rig Hands | Linemen | 100 | 100 | 1.0 | 4 | Infantry | Vehicles |
| Rocket squad | Wildcatters | Breakers | 300 | 90 | 0.9 | 5 | Vehicles, buildings | Infantry |
| Scout tank | Flarejack | Swift | 600 | 300 | 1.8 | 4.5 | Infantry | Rocket squads, tanks |
| Tank | Bullhead | Torque | 1 000 | 650 | 1.1 | 5 | Vehicles | Massed rocket squads |
| Artillery | Mortar Rig | Arcline | 900 | 200 | 1.0 | 9 (minimum 3) | Buildings, groups | Anything close |
| Tanker | Tanker | Brine Runner | 1 200 | 800 | 1.1 | - | - | Everything |
| HQ vehicle | Spudder | Hubcar | 2 500 | 1 500 | 0.7 | - | - | Everything |

Tread contact (row 255, Michael 2026-12-25, ADR 0070): the four tanks run enemy infantry over as they
drive through it (20 hit points a tick of contact), and the two harvesters do at 10, only on their
owner's move order. Own infantry is never hurt. An attack stops at weapon range, so it runs nobody
over. Massed rocket squads that see one tank coming still kill it before it reaches them.

The numbers are Ironward's: heavy, robust, slow. Facet is fast, precise and
fragile: Linemen 1.1 tiles/s and 70 HP with a rifle that hits 15 (Ironward's 12), Breakers
range 5.5, Swift 2.2 tiles/s and 220 HP, Torque 1.4 tiles/s and 600 HP, Arcline range 10 and
160 HP, Brine Runner 1.32 tiles/s carrying 450, Hubcar
1.0 tiles/s and 1 100 HP. Squads show three figures. Artillery needs a radar. The HQ vehicle
(unarmed) needs the radar too; one at a time per player, queued ones counted (ADR 0063).

Armour classes: infantry, light, heavy, building. Weapons deal a percentage of damage per class;
the table lives in `data/`.

## Damage and destruction
How a building or vehicle looks as it is shot (Michael's sheets of 2026-11-03 and his answers of
2026-11-04 and 2026-11-09; ADR 0028, ADR 0029 and ADR 0034). It is a look only: the stages change
no rule, and the hp, the health bar and the fight are the same with or without them. The thresholds
and every time below live in `data/life_settings.tres`.

Buildings show the damage in their shape, not only in their colour:
| Stage | Hp left | Shape | Surface | Fire and smoke |
| --- | --- | --- | --- | --- |
| Whole | above 2/3 | whole | clean | none |
| Damaged | 2/3 down to 1/3 | no picture of its own: it looks whole (ADR 0034) | clean | thin grey smoke only (P754), except that a cracked gas tank also burns as a jet with a weak glow (Michael, 2026-12-01) |
| Critical | under 1/3 | a part has collapsed and the inside shows: floors, rebar, beams, dark rooms | soot over the breaks; little team colour left | fire lit from inside, thick black smoke |

- **Materials break their own way:** concrete along its joints with rebar sticking out, steel bends
  and twists (never shatters), glass breaks into dark holes with the frames left, tanks and spheres
  crack, burn as a jet and then tear open, masts and towers snap at one point and fall one way.
- **Smoke and fire are effects, not drawn into the building**, so they move, and which of a
  building's points burn differs between two of the same building.
- **A hit** gives a short white flash where it lands and a few small chips.
- **Destroyed (0 hp):** a flash and a burst, the building sinks into itself behind a dust cloud, and
  when the dust settles a scorch crater is left (the refinery's is the largest). Smoke rises from the
  crater for 8 seconds and embers glow for 15. There is no ruin, and the camera does not shake.
- **Vehicles:** a soot scar under half their hp; under a quarter a charred patch, a loose skirt plate
  or fender, and a small fire with smoke that trails behind them.
- **Fog:** a stage, a collapse and its crater show only where the player sees them; a building seen
  and then hidden keeps the stage it had when last seen.

## Superweapons (MVP)
One per faction, built after the radar. It charges for 5 minutes from completion; then the player
taps its button and a spot and confirms:
- **Deep Bore** (Ironward): after a 3-second warning every player sees, the ground splits
  and everything within 3 tiles, own units and buildings included, takes heavy damage.
- **Dusk Array** (Facet): at once and with no warning, every enemy building within 4
  tiles takes an overload hit (200 damage, enough to finish off a badly damaged building) and
  goes dark for 30 seconds: no power, defences silent, production paused, and no sight, so the
  fog closes in wherever only those buildings saw. If it catches the victim's radar building and
  they have no other working one, their radar goes dark for that time too: one case of the radar
  rule under "Buildings" (ADR 0062).
  Units are not affected: they keep moving, shooting and seeing with their own eyes.

No freeze weapons. The Phase 3 dummy opponent never builds or fires one; Phase 4's AI does.

## Maps (MVP)
Every skirmish map is generated from a map seed (Michael, 2026-11-28: "a generator that just
generates maps, so we have no fixed maps"; ADR 0055, plan rows P680-P699). The player picks one of
three landscape types and one of three sizes; the Skirmish screen offers a fresh map of that type,
and START plays the map its picture shows:
- **Open Plains**, **River Valley** and **High Ground** (the ids `kestrel_flats`, `map_2` and
  `map_3` name the types, so progression, trophies and stats keep their keys). Rank opens River
  Valley and High Ground (Meta progression).
- SMALL, MEDIUM or LARGE: 48, 56 or 64 tiles square, MEDIUM at first (Michael, 2026-12-15).
- The land is natural: plateaus and raised corners with ramps up to them, cliffs, lakes and rivers
  with bridges and fords, woods and small abandoned houses. High ground is playable: it sees down,
  and low ground does not see up without a spotter (ADR 0055).
- Two players, mirrored across the screen's diagonal (a transpose), so both seats see the same
  land the same way round. Each base has 2 safe fields of its own kind; the middle has 2 contested
  fields and chokepoints. Each field is the nearer base's (Economy); a map gives both seats equal
  own cells, no field as near one base as the other, and the gap between kinds (the generator and
  `MapCheck`, ADR 0055 section 12).
- A map is validated before play (reachability, build space, ore balance, symmetry); a seed whose
  map fails is passed over for the next one. NEW MAP draws a fresh seed. The map code names the
  landscape, size and seed, so a map can be shown, shared and played again; replays and resumed
  matches store only that spec, never the map itself.
- Fog of war: unexplored is a very dark blue-grey (Michael, 2026-11-09; ADR 0035; the colour
  #1B2430 shipped with P215, 2026-12-09), explored but not visible shows the last known buildings,
  and the map's edge fades into a mist.
- Fixed, hand-built maps remain only where a fixed layout is the point: missions (Michael,
  2026-11-28; ADR 0056 §12), the tutorials, the perf scenes and the test and balance fixtures. The
  three fixed skirmish maps players used to pick (Kestrel Flats, Heron Fords, Curlew Crags) stay
  in the project as the templates of the three types, the fallback when no seed gives a usable
  map, and CI's fixed-map controls; players no longer choose them.

## AI difficulty
- Easy: slow reactions, weak build order, small attack waves.
- Normal: standard build order, scouting, mixed armies.
- Hard: better economy and unit control. No extra vision. No income bonus at first: a 20% income
  bonus comes only if Hard proves not hard enough against Normal (ADR 0030, Michael's answer of
  2026-11-06).
- Building repair: Normal and Hard mend damaged buildings; Easy never does (ADR 0037).
- The satellite: Normal and Hard build the space centre and fire the sweep by the same rules as
  the player, as soon as it is charged; Easy builds none (ADR 0036, Michael's answer 4 A). They
  research the satellite before they can fire it, as the player does (ADR 0062).
- Normal and Hard rebuild a lost Headquarters with their own HQ vehicle; Easy does not (ADR 0063,
  Michael's answer 6 A).
- Easy and Normal hold back to the player's level in a Skirmish (ADR 0069, Michael's answers of
  2026-12-16): the computer queues no more army once its army would pass a share of the player's
  strength (Easy 25 % of the army, defences not counted; Normal 70 % of the army and half the
  defences; peak of the last minute, with a floor: Easy 500, Normal 2000; rows 242, 253,
  268, 276, 278 and 280, the 70 % by Michael, 2026-12-23), so it never plays above its level and better play always pays. Hard does not hold back. The player is
  not told. Missions and lessons do not adapt.
- Against a player who lifts that cap above its floor, Normal picks more of what counters the units
  it has seen itself (row 278): a smaller army of a better mix, never better aim.
- Normal recovers from a raid (row 278, Michael 2026-12-23): in a Skirmish, with its last harvester
  dead and too few credits for a new one, it cancels what it has queued, then sells its radar and
  its defences, until it can pay for a harvester (or a refinery, if that is gone too). It gets no
  credits a player would not get. Easy and Hard do not.
- Room to build up (row 242, Michael 2026-12-16: "the attacks are too big and too frequent"): after
  each wave Easy waits up to 3 minutes and Normal up to 90 seconds before the next; an Easy wave
  goes home once it has lost half its strength or is outnumbered, and Easy never makes an all-in
  push. Easy's first wave waits until 12 minutes (row 253, Michael 2026-12-17: "smashed in 10
  minutes"). An Easy wave takes at most 2,500 credits of units (row 268, Michael 2026-12-22: "Easy
  is still too hard"). Easy earns a quarter of what its harvesters bring home (row 276, Michael
  2026-12-22: "Easy is still far too hard"), so it cannot replace every loss at once. Skirmish only: the campaign finales keep the earlier Easy (easy_finale).
- **Read only to hold back** (ADR 0069 §2): to know the player's strength, Easy and Normal read
  three totals of the human (army value, armed buildings, harvesters), fog or not. They use them
  only to lower their own output, never to find, scout or counter the player. That is the one
  exception to "No extra vision".

### How difficulty is judged
(Michael, 2026-12-16.) The AI is built to play against people. A result between two AIs says little
about how hard a level feels to a person on a phone: an AI that only draws against itself may still
be Hard for a person.
- **AI-vs-AI runs in CI measure** stability (matches finish, nothing crashes, a seed replays the
  same), the order Easy < Normal < Hard, and the balance of factions and units. They do **not**
  measure how hard a level feels to a person.
- **Human difficulty is set by human playtests on a phone**: Michael first, then testers (ROADMAP
  row AI-H1). The Phase 5 gate already asks for a median match of 8-10 minutes in human-vs-AI
  playtests.
- **The levers** that make a level easier or harder for a person are the level's data in
  `data/ai/difficulty/easy.tres`, `normal.tres` and `hard.tres` (`AiDifficultyDef`), for example
  `reaction_ticks` (how long a threat waits before the AI answers it), `commands_per_think_max` (its
  action rate), `build_order_tier`, the attack waves (`wave_first_tick`, `wave_first_strength`,
  `wave_growth_percent`, `all_in_tick`), the retreat rules, building repair (`mend_below_percent`)
  and `rebuild_hq`. How often the AI thinks is `think_period` in its AI definition
  (`data/ai/opponent_fossil.tres` and `opponent_renew.tres`), the same at every level. No numbers
  here: the files hold them.
- **The AI's edge over a touch player** is perfect multitasking: it runs its economy and its army at
  once and pays nothing for input. Its limits are its think cadence and its sight: it sees only what
  its units see, as the player does. Playtests decide whether Easy and Normal need more handicaps,
  such as slower reactions or a lower action rate.

## Meta progression
Commander rank from XP (win, loss, difficulty bonus). Unlocks: landscape types, Hard difficulty, cosmetic
Headquarters skins; all eight team colours are open from the start. Everything can be unlocked
without watching ads.
Rewarded ads offer double XP after a match and +500 starting credits for the next match.
- At launch (Michael, 2026-11-15; ADR 0045): XP by outcome and level plus a capped bonus per minute;
  surrender counts as a loss, an abandoned match gives nothing, each tutorial lesson pays once.
  Rank 2 opens map 2, rank 3 Hard, rank 4 map 3 (about five matches); each rank gives a title and
  an insignia. **Headquarters skins come after launch**, not at launch (the art page is nearly
  full). Kestrel Flats, Easy and Normal are open from the start.
- Trophies (Michael, 2026-11-27; ADR 0054): 16 trophies on the Rank screen, earned once and kept
  (lessons, wins per level, side and map, and four skill feats), beside a progress block (wins
  per map and level, lessons, matches, wins, time). A trophy pays no XP and no cosmetic at launch,
  and no ad is tied to one.

## Missions (Phase 5b, before launch)
Michael asked for missions that can be completed on 2026-11-29, and the same day for more creative
missions, for both sides, at launch. Decision: ADR 0056, accepted 2026-11-29. Plan:
`docs/plans/2026-11-29-missions.md`.
- A mission is a match on a fixed, hand-built map with its own goals and bonus goals, a briefing,
  the goals on screen and a result that ticks them off.
- Goals include building, holding an area, destroying a target or a base, finding and freeing
  captives and leading them to a pick-up point, finding a hidden object and carrying it home,
  visiting several points, setting charges, staying unseen, claiming an abandoned vehicle and
  guarding a convoy that drives itself.
- The enemy is the computer opponent set up per mission, plus scripted waves and alarms.
- Two chapters of six missions ship, with different missions, from easy to hard: Ironward's "The
  Treadline" and Facet's "Still Air". Missions unlock in order within a chapter and give up to three
  stars (win, all bonus goals, a fast win). The first win of a mission pays XP once (ADR 0045).
- A mission left halfway starts over; it is not resumed.
- The fast-win star's par time is the mission bots' longest win plus half, rounded up to the minute
  (P719; approved by Michael 2026-12-03); a mission's own clock caps it (Still Air 11:00 of 12:00),
  and Glass Farm, which lasts 8:00, has par 8:00.
- After a lost mission the player may choose a rewarded "Retry with +500 credits"; that try cannot
  earn the third star.
- Text only. Each side's messages are signed by its own commander: Ada Ferrow (Ironward) and
  Teo Saarel (Facet), approved by Michael 2026-11-29, for Phase 7 to screen.

## Monetization
Rules in the `admob-policy` skill: no ads in battle but one banner at the foot of the open pause
menu (Michael, 2026-11-05), rewarded by choice, capped interstitial after a match, banners only in
menus, plus a Remove ads purchase.

## Art and audio
Rules in the `svg-art-style` skill: an isometric 2:1 view (ADR 0023) in a flat-shaded, muted vector
look with one light from the north-west. Units, turrets and most buildings are simple 3D models that
the in-repo generator (`tools/artgen/`) draws as SVG in every direction; team colour shows as bands
in the player's colour.
Audio: mechanical sounds and short spoken lines (units and a commander per side), CC0, generated
or AI-made under ADR 0057.
- At launch (Michael, 2026-11-15; ADR 0041): sound effects and music only under CC0 or CC-BY (each
  file with an `assets/CREDITS.md` row; CC-BY credits shown in the Licences screen) or made in this
  repository (`tools/sfxgen/`); no asset-store packs and no AI audio from outside tools. Three music
  pieces: a calm menu loop, a driving battle loop without a lead melody, and short victory and
  defeat stings; a composed theme later. You hear only what you can see. The tutorial is text
  only, with no sound of its own and no narrator.
- Unit voice lines (Michael, 2026-11-29; ADR 0057): units answer the local player's selections
  and orders with short spoken lines such as "Yes, commander" (6 to 8 per side; Ironward heavy and
  industrial, Facet fast and precise), made with ElevenLabs' AI voices on a paid plan and marked
  AI-made. An order no line answers keeps only its button's click, or nothing.
- Commander voice (Michael, 2026-11-30; ADR 0057 Amendment 1): the beeps of the battle screen go.
  An officer of your side speaks short original English lines, in that side's existing unit voice,
  when you order a building, a unit or research, when a building is ready to place and when it is
  placed, when units come out, when you cannot pay, when power runs low, when something of yours
  is hit, when a building is lost, when research is done and when your strike is ready. One line at
  a time; the music and effects dip under it. A Settings switch turns it off (then these events
  are silent; the HUD still shows them) and a slider sets its volume. Menu clicks stay. Nothing
  else is voiced.

## Air, anti-air, engineering centre, space centre (Phase 4b, before launch)
Michael asked for this on 2026-11-09: an airfield and aircraft, air defence, more buildings, an
engineering centre that develops better bombers, and a space centre whose satellite makes the fog
disappear. The same day he added an aircraft that carries infantry, infantry that fly with drones,
and the repair of aircraft. Decision: ADR 0036, accepted 2026-11-09. Plan:
`docs/plans/2026-11-09-air-and-tech.md`. It is built after the Phase 4 gate and before Phase 5
(Michael's answer 2 A), with the ground support below.

Everything below is a starting value for the balance runs. The real numbers live in `data/`.

**How it plays**
- **Aircraft hover and fly straight** over rock, water and buildings. There is no runway, landing
  or fuel.
- **Who hits aircraft:** anti-air buildings, rocket squads and fighters. The low-flying drone
  squads are also hit by rifle squads and the Redoubt. Everything else (tanks, artillery, the Rail
  Battery, bombers) hits only the ground.
- **The airfield.** Each one serves 4 aircraft on its pads, which is the cap on aircraft. A bomber
  carries 2 bombs, flies home by itself when it is empty, reloads on its pad, and waits there. An
  aircraft on its pad is repaired for credits. The "Home" button sends selected aircraft home.
- **The transport** carries squads:
  - Select squads, tap "Board" and then your transport; the transport flies to them and they
    climb in.
  - "Unload" and a tap on the ground drop them there.
  - If the transport is shot down, the squads aboard are lost.
- **Drone squads** are infantry carried by drones at low height. They are built at the barracks
  once you have an airfield, and they cross cliffs and water.
- **The engineering centre** researches two bomber upgrades, each once per match, in the Research
  tab: heavier bombs (+25 % damage) and a tougher hull (-25 % damage taken) (answer 5 A). It also
  researches the satellite, once per match and only while you own a finished space centre
  (Michael, 2026-11-30; ADR 0062).
- **The satellite is researched first** (Michael, 2026-11-30; ADR 0062). A space centre whose
  owner has not researched it has no button. When the research is done, the space centre starts
  its charge; one finished later charges from its completion. The research is kept for the match:
  if the space centre falls, a new one charges and fires again with no second research.
- **The space centre** charges once, for 3 minutes. Then its button lifts the fog over the whole
  map until that space centre is destroyed (answer 3 B). There is no timer and no recharge. The
  button cannot be fired while you are on low power.
  - A Dusk Array blackout on the space centre, or low power, pauses the sweep, as it silences
    defences. The sweep comes back by itself when the blackout ends or the power returns.
  - Ground the sweep showed stays explored, and the buildings it showed stay as last seen.
  - The enemy sees a warning when it starts, then an indicator for as long as it lasts: lit while
    on, dimmed while paused.

**Buildings (12 per faction with these four)**

| Role | Ironward | Facet | Size | Cost | Power | Requires | Purpose |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Airfield | Flight Yard | Glide Deck | 3x3 | 1 500 | -40 | Radar | Builds aircraft (Flight tab); 4 pads: reload, repair |
| Anti-air | Burst Stack | Sky Needle | 1x1 | 700 | -20 | Barracks | Shoots high and low air only |
| Engineering centre | Draft Shop | Lens Works | 2x2 | 1 200 | -40 | Airfield | Research tab: bomber upgrades and the satellite |
| Space centre | Skyrig | Zenith | 3x3 | 2 000 | -60 | Radar | Satellite (Survey Eye, Sunward), once researched: the whole map visible until it falls |

**Units (Ironward numbers, then Facet's take)**

| Role | Ironward | Facet | Cost | HP | Speed (tiles/s) | Range (tiles) | Hits | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Fighter | Torchjet | Glint | 900 | 260 | 3.0 | 5 | air | No ammo limit. Facet: 3.6 tiles/s, 200 HP |
| Bomber | Drillhead | Sunfall | 1 400 | 500 | 1.8 | 3 | ground | 2 bombs, then home to reload. Facet: 2.2 tiles/s, 380 HP |
| Transport | Skyhauler | Ferrywing | 1 000 | 600 | 1.6 | - | - | 3 squads. Facet: 800 credits, 380 HP, 2.4 tiles/s, 2 squads |
| Drone squad | Hoist Crew | Kite Crew | 350 | 140 | 1.4 | 4 | ground | Flies low. Facet: 300 credits, 90 HP, 2.0 tiles/s |

**Upgrades:** Heavy Bombs and Plated Hull (Ironward), Focus Bombs and Glaze Hull (Facet). The names are Michael's first choices (answer 1 A, ADR 0036 §16); Phase 7's trademark
search checks them. The satellite research items carry the satellites' names, Survey Eye
(Ironward) and Sunward (Facet) (ADR 0062).

Note (2026-11-13, P26bw, the lead's correctness fix; Michael may object): the bomber's range is 3
tiles, not 2.5. Its weapon `range` and its `acquire_range` are both 3.0 tiles. At 2.5, a bomber that
attacks a 3x3 building from a diagonal stops at the corner of the approach ring, 2.83 tiles from the
building's centre, and never drops its bombs. The data rule that every weapon reaches that corner
(`test_defs_data.gd`) has its floor at 2.829 tiles.

Note (2026-11-13, P26bw, the lead's decision from the P247 review): starting values for the
engineering centre and its upgrades, which this section and ADR 0036 left open. They are starting
values; P255's balance run tunes them.
- **The engineering centre** (both factions): 900 HP, 360 build ticks (24 s), sight 5 000
  milli-tiles (5 tiles). That is in line with today's 2x2 buildings: 800-1 000 HP and sight 5 tiles
  for all of them, and a build of 360 ticks just above the radar's 300, for a dearer building.
- **The four upgrades:** each costs 800 credits and takes 1 350 ticks (90 s) of research. The bomb
  upgrade and the hull upgrade are a pair of equals, so they cost the same.

Note (2026-11-30, P840, ADR 0062 §7; Michael's yes of the same day): starting values for the
satellite research. They are starting values; P849's balance run tunes them.
- **Survey Eye and Sunward:** each costs 1 500 credits and takes 900 ticks (60 s) of research.
  The space centre's 2 700-tick (3-minute) charge follows, so the first sweep comes 4 minutes after
  the space centre at the earliest, and the satellite costs 3 500 credits in all. Equal for both
  factions, as the upgrades are.

**Looks, in each faction's own style**
- **Ironward:** riveted olive steel, gas bottles and flare-stack exhausts.
  - The fighter is a stubby delta with one big intake.
  - The bomber is a fat twin-boom lifting body with a drill-bit nose.
  - The transport is a heavy cargo helicopter: a boxy body, a five-blade main rotor, a rear ramp and wheels.
  - The drone squad is soldiers in open single-seat gyrocopters.
  - The anti-air gun is a stack of four short barrels on a concrete drum.
  - The space centre is a launch tower built like a drilling derrick.
- **Facet:** white ceramic, glass and blue-grey.
  - The fighter is a slim forward-swept wing with a glass canopy.
  - The bomber is a wide solar-topped flying wing.
  - The transport is a light white utility helicopter with an enclosed tail fan and skids.
  - The drone squad is soldiers on powered hang-glider trikes under delta wings.
  - The anti-air is a glass needle on a turning ring.
  - The space centre is a white tower with a solar collar (Michael, 2026-11-12: tower, not spire).
- **Looks we never use:** no tandem twin-rotor transport, no jet-pack infantry and no dish uplink.
  Those belong to other games.

**More buildings: what else a complete mobile RTS could have**
- **Repair building:** in "Ground support" below. Aircraft are repaired at their airfield only.
- **A forward outpost that extends where you may build:** worth it later, once the balance runs
  show whether far oil fields matter.
- **Not planned:**
  - walls and gates: they are fiddly to place on a phone and costly for path finding;
  - storage or silos: credits have no cap, so they would add nothing;
  - jammers and a second defence tier: more to learn with little new play.

## Ground support (Phase 4b, before launch)
Michael asked on 2026-11-09 for an infantry carrier, repair of damaged tanks, a medic and a
minelayer with hidden mines; the lead added sale, building repair and hold position. Decision:
ADR 0037, accepted 2026-11-09 (answers 1 A, 2 A, 3 A, 4 B, 5 A). Plan:
`docs/plans/2026-11-09-ground-support.md`. Built with the air design, in three waves.

**How it plays**
- **Sell:** select your building and tap Sell twice. You get half its price back, scaled by its
  health. Selling your last production building asks first, because it loses the match. The
  Headquarters cannot be sold.
- **Mend:** select a damaged building and switch Mend on. It repairs 10 HP a second for credits
  (a full repair costs 30 % of the price) and switches off at full health. It mends while blacked
  out or on low power.
- **Repair vehicles:** a damaged vehicle shows a Repair button; it drives to the nearest repair
  building of yours and is repaired there for credits. Aircraft use their airfield instead.
- **Medics** heal nearby squads (never vehicles, drone squads or themselves) for free, and walk to
  hurt squads when idle.
- **Ground carriers** use the transport's Board and Unload. Squads inside cannot shoot. If the
  carrier is destroyed, the Bunk Wagon's squads get out with half their health; the Linecar's die.
- **Mines:** select minelayers, tap Mine, tap the ground and confirm. A mine arms after 1 second
  and blows up under the first enemy ground unit; aircraft and drone squads fly over. Your mines
  never go off under your units and never hurt them (answer 3 A). Up to 12 laid mines per player.
- **Finding mines:** an enemy mine is hidden until one of your minelayers (3 tiles) or scout tanks
  (2 tiles) sees it. A found mine stays marked. A minelayer standing on a found mine clears it in
  2 seconds; a Deep Bore rupture clears every mine it hits.
- **Hold:** a toggle for selected units. Holding units fire at what comes in range but never leave
  their path to chase, and stop where they are when their attack target is gone (answer 4 B).
  Ranks, patrol and hold fire come in later updates.
- **Guns first:** units without a direct order, yours and the enemy's, shoot at a building that can
  shoot at them before one that cannot, when both are in reach. Enemy units still come before
  buildings for the weapons that hurt them more.

**Buildings (13 per faction with the repair building)**

| Role | Ironward | Facet | Size | Cost | Power | Requires | Purpose |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Repair building | Weld Shed | Drone Dock | 2x2 | 800 | -20 (Drone Dock -30) | Vehicle factory | Repairs vehicles; Weld Shed: 2 at a time, fast, short reach; Drone Dock: 4 at a time, slower, wide reach |

**Units (13 types per faction, 26 in all)**

| Role | Ironward | Facet | Cost | From | Notes |
| --- | --- | --- | --- | --- | --- |
| Medic squad | Patchers | Menders | 300 | Barracks | Unarmed. Patchers 110 HP, heal 1 squad; Menders 70 HP, 1.2 tiles/s, heal 2 squads in a wider reach |
| Ground carrier | Bunk Wagon | Linecar | 700 (Linecar 500) | Vehicle factory | Unarmed. Bunk Wagon tracked, 700 HP, 1.0 tiles/s, 4 squads; Linecar wheeled, 320 HP, 2.0 tiles/s, 2 squads |
| Minelayer | Shot Truck | Seeder | set in the data row (P290) | Vehicle factory, needs a radar | Unarmed, finds mines. Shot charge: 60 credits, 1-tile blast, strong against vehicles. Pulse seed: 50 credits, 1.5-tile blast, better against squads |

Note (2026-11-15, P26bz, from P290's data): starting values; the balance runs tune them. The four
units are in `data/units/` and on the build menu (the carriers since P291, the minelayers since P292).
Speed is in
milli-tiles a tick (67 = 1.0 tiles/s); build time in ticks (15 a second); sight and finding reach in
milli-tiles.

| Unit | Cost | HP | Armour | Moves | Speed | Build | Sight | Other |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Bunk Wagon | 700 | 700 | heavy | tracked | 67 (1.0 tiles/s) | 300 (20 s) | 6 000 (6 tiles) | 4 seats, squads keep 50 % on its death |
| Linecar | 500 | 320 | light | wheeled | 133 (2.0 tiles/s) | 225 (15 s) | 7 000 (7 tiles) | 2 seats, squads lost (0 %) |
| Shot Truck | 500 | 450 | light | wheeled | 93 (1.4 tiles/s) | 300 (20 s) | 6 000 (6 tiles) | shot charge 60 credits; finds mines at 3 000 (3 tiles) |
| Seeder | 450 | 250 | light | wheeled | 147 (2.2 tiles/s) | 225 (15 s) | 7 000 (7 tiles) | pulse seed 50 credits; finds mines at 3 000 (3 tiles) |

- **The mines** (percent of damage against infantry, light, heavy, building): shot charge 160
  damage, 50/120/120/100 %, blast 1 000; pulse seed 100 damage, 150/80/50/100 %, blast 1 500.
- **Scout tanks** (Flarejack, Swift) find mines at 2 000.
- **Radii** (body, selection, formation spacing): Bunk Wagon and Shot Truck 450/600/1 400,
  Linecar and Seeder 400/500/1 200.

**Looks:** the Weld Shed is an open steel shed with a crane arm and a welding flash; the Drone Dock
a white ceramic rack of small hexagonal drones. Medics carry their side's own kit mark (an orange
band, a mint ring), never a red cross, crescent or crystal. No passenger fires from a carrier's
roof, and no small drone rides on a vehicle: those are other games' looks.

## Not in version 1
Online multiplayer, a full story campaign (chapters beyond the two launch chapters,
cut-scenes, voices, a world map), naval units, map editor.

## Targets to validate after launch
Day-1 retention, median session length and the share of players who accept a rewarded offer,
measured with AdMob reports and Play Console vitals.
