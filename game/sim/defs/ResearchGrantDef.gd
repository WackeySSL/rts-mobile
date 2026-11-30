class_name ResearchGrantDef
extends Resource
## One upgrade a scenario gives a player at the start (ADR 0062 section 5): `WorldLoad` sets the
## bit after prepare(). It starts no charge. Plain data.

## The player index (1 or more).
@export var player: int = 1
## The upgrade; it must be in the match's faction lists, else the grant is skipped.
@export var upgrade: UpgradeDef
