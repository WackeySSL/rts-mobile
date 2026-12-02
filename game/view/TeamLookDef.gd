class_name TeamLookDef
extends Resource
## The team look beyond the players' triads (`data/team_look.tres`). `neutral_triad` is what a
## neutral unit (owner 0) of a mission wears until it is claimed (B36, Michael 2026-12-02): light,
## mid and dark `#RRGGBB`, as a `FactionDef.key_triad` is written.

@export var neutral_triad: PackedStringArray = PackedStringArray(["#C9CDD1", "#9AA0A6", "#6B7178"])
