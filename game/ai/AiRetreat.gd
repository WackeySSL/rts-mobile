class_name AiRetreat
extends RefCounted
## The wave's pull-back and recall (P180, AI2a's press guard), moved out of `AiArmy` to make room
## in it (no behaviour change). Static: the tally, the counters (`retreats`, `recalls`) and the
## order helpers stay on the `AiArmy` passed in.

## Whether the wave is beaten (its value is under `retreat_percent` of its launch value, or the
## seen enemy value near it passes `retreat_ratio` percent of its own) and so goes home with a
## `MOVE`, asking again next think when that is refused. Or recalled: the seen enemy value near the
## threat at the base passes `retreat_ratio` percent of the home squad's, and the wave disbands
## into the home squad at once (`recalls`, not `retreats`), so the standing defence sends it to the
## threat. True when either happened. The army keys go when the wave held them (judged before the
## state changes). With the press on (AI2a, `AiPress`), only a collapse pulls the wave home, and
## the recall's threat must outweigh the home squad plus `recall_wave_percent` of the wave.
@warning_ignore("integer_division")
static func pull_back(
	army: AiArmy, view: PlayerView, memory: AiMemory, out: Array[Command]
) -> bool:
	var weak: bool = false
	if army.press.on():
		# The press (AI2a): only a collapse pulls the wave home (the recall's guard is below).
		var near: int = army._near(view, memory, army._wave_at)
		weak = army.press.collapsed(
			memory, army._wave_value, memory.squad_launch_value[AiArmy.WAVE], near
		)
		if not weak and beaten(army, view, memory, near):
			army.press.hold(memory)
	else:
		weak = beaten(army, view, memory, -1)
	var guard: int = army._home_value + army._wave_value * army.recall_wave_percent / 100
	if not weak and army.retreat_ratio > 0:
		# The recall: a threat at the base that outweighs the home squad plus `recall_wave_percent`
		# of the wave calls the wave home, to defend (not a retreat).
		if (
			army._threat_on
			and army._near(view, memory, army._threat_at) * 100 > guard * army.retreat_ratio
		):
			army._disband(memory)
			army.recalls += 1
			# The home goal left at the staging point would make the next slot's defence or return
			# order nothing: the recalled units must get an order.
			if (
				memory.squad_goal_x[AiArmy.HOME] == memory.staging_x
				and memory.squad_goal_y[AiArmy.HOME] == memory.staging_y
			):
				memory.squad_goal_x[AiArmy.HOME] = AiMemory.NONE
				memory.squad_goal_y[AiArmy.HOME] = AiMemory.NONE
			return true
	if not weak:
		return false
	var held: bool = army._wave_holds_army(memory)
	var stage: Vector2i = Vector2i(memory.staging_x, memory.staging_y)
	var ids: PackedInt32Array = army._members(memory, true, AiArmy.WAVE)
	if army._order(view, memory, out, ids, stage, AiMemory.Owner.STAGING, AiArmy._at(stage)):
		memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.RETREAT
		memory.squad_goal_x[AiArmy.WAVE] = stage.x
		memory.squad_goal_y[AiArmy.WAVE] = stage.y
		memory.squad_focus[AiArmy.WAVE] = AiMemory.NONE
		memory.siege_target = AiMemory.NONE
		army.retreats += 1
		if held:
			memory.release_owner(AiMemory.Owner.ARMY)
	return true


## P180's retreat tests: the wave's value under `retreat_percent` of its launch value, or the
## seen enemy value near it (`near`; read here when -1) over `retreat_ratio` percent of its own.
static func beaten(army: AiArmy, view: PlayerView, memory: AiMemory, near: int) -> bool:
	if (
		army.retreat_percent > 0
		and army._wave_value * 100 < memory.squad_launch_value[AiArmy.WAVE] * army.retreat_percent
	):
		return true
	if army.retreat_ratio <= 0:
		return false
	var foes: int = near if near >= 0 else army._near(view, memory, army._wave_at)
	return foes * 100 > army._wave_value * army.retreat_ratio
