class_name Deploy
extends RefCounted
## The HQ vehicle's deploy state (ADR 0063). P852 declares only the constants; the DEPLOY command,
## the arrival and set-up (`run`, P854) and the swap (`finish`, P855) come in later rows, so
## nothing in the sim writes `deploy_cell` or the mode yet.

## `carry_mode` of a vehicle that drives to its spot and sets up there (after `Carry` 1 UNLOAD and
## `Mines` 2 LAYING and 3 SWEEPING).
const DEPLOYING: int = 4
## The `build_left` mark of a vehicle that deployed this tick: hit points 0, REMOVE takes it out
## with DIED flag `Removal.FLAG_DEPLOYED` and `Outcome.count_losses` counts no loss. -4 and -5 are
## ADR 0056's EXTRACTED and CLAIMED.
const DEPLOYED: int = -6
