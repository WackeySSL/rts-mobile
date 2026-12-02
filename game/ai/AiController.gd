class_name AiController
extends RefCounted
## One computer player (ADR 0020 section 2, plan row P83). A controller reads the match only
## through a `PlayerView`, answers with `Command`s appended to a list and keeps no Resource and no
## Node, so the tick job's walk (ADR 0020 section 3) stays green: a subclass copies its `AiDef` into
## ints and arrays when it is made. It uses no clock; its only random numbers come from `rng`, the
## match's stream for this player (`DetRandom.STREAM_AI_BASE` plus the player id).
##
## The driver (`AiDriver.think_all`, plan row P82) calls `think` on every tick where
## `(tick + think_offset) % think_period == 0`, each time with a fresh `PlayerView`. `think` itself
## does not test the tick: a call is a turn.

## The player the controller plays, from 1.
var player_id: int = 0
## Ticks between two thinks, and the shift that puts a think on a tick whose step does not end in a
## checkpoint (ADR 0020 section 2). 1 and 0 think on every tick.
var think_period: int = 1
var think_offset: int = 0
## The player's random stream. A controller that needs a draw takes it here and nowhere else.
var rng: DetRandom = null

## Counters a harness reads from any controller without a cast (ADR 0030 section 3). `work` is the
## passes over the view's rows the last think made (reset at the start of each think; the view's
## own pass counts 1 and a slot adds at most 2 more, section 4; a manager counts its items in its
## own ints, never here), `work_max` its largest value over the match. The rest only grow: waves
## launched, retreats ordered, scouts sent, superweapon shots, and Commands appended. `DummyAi`
## fills `commands` only.
var work: int = 0
var work_max: int = 0
var waves: int = 0
var retreats: int = 0
## Counters after a won defence fallen due (AI3, `OpponentAi` only).
var counters: int = 0
var scouts: int = 0
var strikes: int = 0
## Dusk Array diagnostics (P577c, read by the smoke harness): fires with a known enemy radar, with
## a producer ring that could cover one, and with the chosen ring over one.
var dusk_fires_radar_known: int = 0
var dusk_fires_radar_coverable: int = 0
var dusk_fires_radar_chosen: int = 0
var commands: int = 0


## One turn: appends this player's Commands to `out` (the caller stamps and records them). The
## base class has nothing to do.
func think(_view: PlayerView, _out: Array[Command]) -> void:
	pass
