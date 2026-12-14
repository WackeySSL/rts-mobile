# P868: the HQ vehicle's proof

Plan row P868 (`docs/plans/2026-11-30-hq-vehicle.md`, ADR 0063). The proof has two parts:

1. The AI-vs-AI sets in GitHub Actions, against their baselines: the cross sets and the two
   mirrors. They check outcomes, match length, and that no more matches reach the tick cap than
   before.
2. A headless scripted match in `tests/sim/`.

The rows it follows are merged on `main`: P852-P867, among them P862 (#949) and P863 (#951).
Michael's gates passed:

- P857 look: 2026-11-30.
- P858 look: 2026-11-30.
- P859 names and texts: 2026-12-01.
- P864 brace frames: 2026-12-01.

## 1. The sets in Actions

No run was dispatched for this row. It reads the push runs of the balance workflow
(`balance.yml`, suite `balance`) that GitHub made on `main`, plus the before-and-after runs of
P867's pull request (#1156).

A row of the HQ vehicle can change an AI-vs-AI match in only three places:

- P859 puts the vehicles in the rosters.
- P866 lets the AI chase a last vehicle.
- P867 lets Normal and Hard rebuild a lost Headquarters.

P852-P855 add the sim state and the DEPLOY Command. No AI sent that Command before P867.

Each run below is compared with the run on the commit just before it. Between each pair,
`git log` shows no other change under `data/`, `game/ai/`, `game/sim/` or `native/`.

| Row | Baseline run (commit) | Run with the row (commit) | Difference in the six sets' summaries |
| --- | --- | --- | --- |
| P859 (#942) | 46607490981 (3db8408f9) | 46612305847 (db62147e3) | Only the two new per-type rows, `fossil_hq_vehicle` and `renew_hq_vehicle`, each with 0 built |
| P866 (#897) | 46612305847 (db62147e3) | 46622510628 (1a7f7cd1f) | None: byte-identical apart from the commit line |
| P867 (#1156) | 48533737218 (f56087505) | 48543012746 (68527bd00, the PR's head) and the push run 48554726129 (9c77cef8e) | None: byte-identical apart from the commit line |

P867's pull request also ran the other AI suites. Both were byte-identical to `main` apart from
the commit line (from #1156's description):

- AI on generated maps: 48543009199 (head) against 48543021356 (`main`).
- Mission bots: 48543017006 (head) against 48543024837 (`main`).

The sets are:

- `tuning`: the cross set, Normal against Normal, Ironward against Facet, 100 seeds.
- `ladder-easy` and `ladder-hard`: Easy or Hard against Normal, cross, 10 seeds each way.
- `fossil-mirror` and `renew-mirror`: 20 seeds each.
- `baseline`: dummy against Easy, cross.

So outcomes, match length and the timeouts at the cap (13 500 ticks) are the same with each row
as without it.

For the record, the numbers on 1a7f7cd1f, after P859 and P866:

| Set | Matches | Victories | Draws | Timeouts | Median length | 90th percentile |
| --- | --- | --- | --- | --- | --- | --- |
| tuning (cross) | 100 | 81 | 0 | 19 | 13.2 min | 15.0 min |
| ladder-easy | 20 | 4 | 0 | 16 | 15.0 min | 15.0 min |
| ladder-hard | 20 | 7 | 0 | 13 | 15.0 min | 15.0 min |
| fossil-mirror | 20 | 17 | 0 | 3 | 13.7 min | 15.0 min |
| renew-mirror | 20 | 19 | 0 | 1 | 12.2 min | 12.9 min |
| baseline | 10 | 8 | 0 | 2 | 10.4 min | 15.0 min |

The numbers on 9c77cef8e, after P867. They equal f56087505's; the rows merged in between
account for the change from the table above.

| Set | Matches | Victories | Draws | Timeouts | Median length | 90th percentile |
| --- | --- | --- | --- | --- | --- | --- |
| tuning (cross) | 100 | 82 | 0 | 18 | 13.6 min | 15.0 min |
| ladder-easy | 20 | 2 | 0 | 18 | 15.0 min | 15.0 min |
| ladder-hard | 20 | 13 | 0 | 7 | 13.6 min | 15.0 min |
| fossil-mirror | 20 | 16 | 0 | 4 | 14.0 min | 15.0 min |
| renew-mirror | 20 | 20 | 0 | 0 | 12.3 min | 13.8 min |
| baseline | 10 | 8 | 0 | 2 | 10.5 min | 15.0 min |

Why no AI-vs-AI match changes (from #1156):

- A side loses only by losing every producer (`Outcome`, P856).
- In these matches the Headquarters falls in the same last push as the factories.
- So no side ever stands with no Headquarters but with a vehicle factory and a radar, and the
  rebuild never starts.
- No AI builds a vehicle otherwise: the per-type rows show 0 built.

The rule shows against a player who destroys the Headquarters alone, and the scripted match
below covers that path.

## 2. The scripted match

`tests/sim/test_hq_vehicle_proof.gd` plays the match on Kestrel Flats with the real data, seed 42,
through `MatchLoop`, using Commands only. Player 1 (Ironward) starts with:

- its Headquarters at (7, 7);
- a vehicle factory at (10, 3);
- a Signal Mast at (4, 11);
- a Turbine Hall at (11, 7);
- 20 000 credits.

The steps:

1. A Turbine Hall at (27, 10) is refused with `TOO_FAR` (`build_reach_tiles` 4). No site starts
   and no price is paid.
2. QUEUE the Spudder. It rolls out no sooner than its `build_ticks` and is paid for.
3. MOVE it east, to (16, 9). It drives there, more than 3 tiles from where it rolled out.
4. DEPLOY it at (24, 8), on open ground. It drives there and sets up for at least its
   `deploy_ticks`. Then it is gone without a loss.
5. The second Headquarters stands on (24, 8), and the first still stands at (7, 7).
6. The same Turbine Hall at (27, 10) now gets `OK`. This is the new Headquarters' south-east
   corner, 18 tiles past the first Headquarters' footprint.
7. The PLACE starts its site, which is paid for and finishes. The match goes on.
