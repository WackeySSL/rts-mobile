class_name AiDriver
extends RefCounted
## The hook between a match and its computer players (ADR 0020 sections 2 and 3, plan row P82).
## think_all() is the only code that hands a World to the AI side: each controller whose turn it is
## gets a fresh PlayerView of its player and appends its Commands to the tick's list. Every driver
## calls it right before MatchLoop.step with that list: TickJob.run() on the thread that runs the
## job (the worker in WORKER, the main thread in SYNC), after the human's drained commands, and
## every headless loop. So the loop stamps and records the AI's Commands like a player's, the
## phone and CI cannot drift, and Replay.play needs no AI. No Node and no rule; its only state is
## the AiBatch it is handed, and its only clock read times the views `build_views` makes (ADR 0065
## section 6). A tick makes only PlayerViews: at a think slot's first tick, those of every seat due
## in the slot (the later ones wait in the batch for their own tick).
##
## think_all() is the lag-0 composition (the views and the Commands of one tick step at once), kept
## for the tests/ai rigs. The shipped path is lagged_tick() (ADR 0038 section 1, ADR 0065,
## accepted): every view of a slot is of the slot's first tick, and the slot's Commands enter one
## step, the first tick after its last think, after the human's; a lone seat's slot is its own
## tick, so its Commands still enter step T+1.


## Lets every controller of `controllers` whose turn it is think, in ascending player order (two of
## one player in list order), each on a fresh PlayerView of its player at `world.tick`, appending
## to `out` after what it holds. A controller's turn is a tick with `(tick + think_offset) %
## think_period == 0`, a period below 1 counting as 1. A null entry is skipped. Nothing thinks once
## the match has ended (`match_end_tick` above 0): the sim drops every Command after the end, and a
## controller cannot see the end through its view. Returns how many controllers thought (0 for a
## tick without a think), which TickJob uses to time the thinks.
static func think_all(world: World, controllers: Array[AiController], out: Array[Command]) -> int:
	if world.match_end_tick > 0 or controllers.is_empty():
		return 0
	var thought: int = 0
	var last: int = -1
	while true:
		var next: int = next_due(controllers, world.tick, last)
		if next < 0:
			return thought
		last = next
		var chosen: AiController = controllers[next]
		var view: PlayerView = PlayerView.of(world, chosen.player_id)
		hand_strength(chosen, strength_for(world, chosen))
		chosen.think(view, out)
		thought += 1
	return thought


## The list index of the due controller that thinks after `last` (-1 for the first), or -1 when
## none is left: the smallest (player, list index) above the one of `last`. A selection without
## scratch storage, O(n^2) with n at most 4. Due: `(tick + think_offset) % think_period == 0`, a
## period below 1 counting as 1; a null entry is skipped.
static func next_due(controllers: Array[AiController], tick: int, last: int) -> int:
	var last_player: int = controllers[last].player_id if last >= 0 else 0
	var next: int = -1
	for index: int in controllers.size():
		var controller: AiController = controllers[index]
		if controller == null:
			continue
		if (tick + controller.think_offset) % maxi(controller.think_period, 1) != 0:
			continue
		var player: int = controller.player_id
		if last >= 0 and (player < last_player or (player == last_player and index <= last)):
			continue
		if next < 0 or player < controllers[next].player_id:
			next = index
	return next


## True when the think slot with thinkers `mask` goes on at `tick`: a controller is due and none of
## the due ones has thought in the slot (ADR 0065 section 1). Allocation-free, O(n x k), n, k <= 4.
static func slot_goes_on(controllers: Array[AiController], tick: int, mask: int) -> bool:
	var any: bool = false
	for index: int in controllers.size():
		var controller: AiController = controllers[index]
		if controller == null or not _is_due(controller, tick):
			continue
		if mask & (1 << index) != 0:
			return false
		any = true
	return any


## True when the Commands of the open slot (thinkers `mask`) land in the step of `tick`: a slot is
## open and does not go on to this tick (ADR 0065 section 2).
static func lands_at(controllers: Array[AiController], tick: int, mask: int) -> bool:
	return mask != 0 and not slot_goes_on(controllers, tick, mask)


## The ticks from `tick` to the landing of the slot that thinks from `tick` on, given the thinkers
## `mask` before `tick`: the `lag_ticks` of the views of a slot that starts at `tick` (0 with
## nobody due). A lone seat is 1, two seats on consecutive ticks 2 (ADR 0065 section 9).
static func lag_of(controllers: Array[AiController], tick: int, mask: int) -> int:
	var seen: int = mask
	var at: int = tick
	while slot_goes_on(controllers, at, seen):
		for index: int in controllers.size():
			var controller: AiController = controllers[index]
			if controller != null and _is_due(controller, at):
				seen |= 1 << index
		at += 1
	return at - tick


static func _is_due(controller: AiController, tick: int) -> bool:
	return (tick + controller.think_offset) % maxi(controller.think_period, 1) == 0


## The strength read of `controller` at `world`'s tick (ADR 0069 section 2): the totals of the
## player it adapts to (`OpponentAi.adapt_target`), or null for any other controller, for a
## target of 0 and for a seat whose cap is off (`AiAdapt.army_percent` 0: Hard). Read from the
## World with the view, only for an adapting seat.
static func strength_for(world: World, controller: AiController) -> SideStrength:
	var opponent: OpponentAi = controller as OpponentAi
	if opponent == null or opponent.adapt_target <= 0:
		return null
	if opponent.adapt == null or opponent.adapt.army_percent <= 0:
		return null  # Hard, or a level with the cap off: no read (ADR 0069 section 4).
	return SideStrength.of(world, opponent.adapt_target)


## Gives `controller` its strength read for the coming think (an `OpponentAi` only).
static func hand_strength(controller: AiController, strength: SideStrength) -> void:
	var opponent: OpponentAi = controller as OpponentAi
	if opponent != null:
		opponent.strength = strength


## The first half of a threaded batch (ADR 0038 section 1, steps 2 and 3, and ADR 0065 section 4):
## fills `batch.turn_controllers` and `batch.turn_views` with the controllers due now and their
## views, in think order, and returns how many. At a slot's start (no slot open) it builds the view
## of every controller due on any tick of the slot, from this World, and queues the later ones; on
## a later tick of the slot it builds none and takes the queued ones due now. Every view carries
## `lag_ticks` to the landing. The thinkers join `batch.slot_mask`. Nothing is built once the match
## has ended (the slot is dropped). The thinks are `think_turns()`'s. Reads the clock for the view
## build times only.
static func build_views(world: World, controllers: Array[AiController], batch: AiBatch) -> int:
	batch.turn_controllers.clear()
	batch.turn_views.clear()
	batch.turn_strengths.clear()
	batch.views_usec = 0
	batch.ahead_usec = 0
	batch.carried_usec = 0
	if world.match_end_tick > 0 or controllers.is_empty():
		batch.drop_slot()
		return 0
	if batch.slot_mask == 0:
		_start_slot(world, controllers, batch)
	else:
		_take_queued(world.tick, controllers, batch)
	return batch.turn_views.size()


## A slot's start: walks the slot forward with the rule of slot_goes_on() and builds each view.
static func _start_slot(world: World, controllers: Array[AiController], batch: AiBatch) -> void:
	var lag: int = lag_of(controllers, world.tick, 0)
	var seen: int = 0
	for ahead: int in lag:
		var tick: int = world.tick + ahead
		if not slot_goes_on(controllers, tick, seen):
			break
		var last: int = -1
		var tick_mask: int = 0
		while true:
			var next: int = next_due(controllers, tick, last)
			if next < 0:
				break
			last = next
			var started: int = Time.get_ticks_usec()
			var view: PlayerView = PlayerView.of(world, controllers[next].player_id)
			view.lag_ticks = lag
			var strength: SideStrength = strength_for(world, controllers[next])
			var took: int = maxi(Time.get_ticks_usec() - started, 1)
			tick_mask |= 1 << next
			if ahead == 0:
				batch.turn_controllers.append(controllers[next])
				batch.turn_views.append(view)
				batch.turn_strengths.append(strength)
				batch.views_usec += took
				batch.slot_mask |= 1 << next
			else:
				batch.queued_controllers.append(controllers[next])
				batch.queued_views.append(view)
				batch.queued_strengths.append(strength)
				batch.queued_tick.append(tick)
				batch.queued_usec.append(took)
				batch.ahead_usec += took
		seen |= tick_mask


## A later tick of an open slot: the queued views due at `tick` go to the hand-off, in order.
static func _take_queued(tick: int, controllers: Array[AiController], batch: AiBatch) -> void:
	while not batch.queued_tick.is_empty() and batch.queued_tick[0] <= tick:
		if batch.queued_tick[0] == tick:
			var controller: AiController = batch.queued_controllers[0]
			batch.turn_controllers.append(controller)
			batch.turn_views.append(batch.queued_views[0])
			batch.turn_strengths.append(batch.queued_strengths[0])
			batch.carried_usec += batch.queued_usec[0]
			var index: int = controllers.find(controller)
			if index >= 0:
				batch.slot_mask |= 1 << index
			else:
				# A driver bug: the seat thinks, but the slot does not know it did.
				push_error("AiDriver: a queued view's controller is not seated (tick %d)" % tick)
		else:
			# A driver bug: a seat misses its think, and every later slot of it shifts by one.
			push_error(
				(
					"AiDriver: a view queued for tick %d was never thought on (tick %d)"
					% [batch.queued_tick[0], tick]
				)
			)
		batch.queued_controllers.remove_at(0)
		batch.queued_views.remove_at(0)
		batch.queued_strengths.remove_at(0)
		batch.queued_tick.remove_at(0)
		batch.queued_usec.remove_at(0)


## The second half: lets each seated controller think on its view, appending to `batch.commands`,
## then drops the views. Runs on the AI thread, which reads nothing but the batch.
static func think_turns(batch: AiBatch) -> void:
	for index: int in batch.turn_views.size():
		hand_strength(batch.turn_controllers[index], batch.turn_strengths[index])
		batch.turn_controllers[index].think(batch.turn_views[index], batch.commands)
	batch.turn_controllers.clear()
	batch.turn_views.clear()
	batch.turn_strengths.clear()


## Step 1 of a tick in either mode (ADR 0038 section 1, ADR 0065 section 2): takes the pending
## thinks into the open slot and, when the slot lands at this tick, appends its Commands to `out`
## after the human's. Returns how many went to `out`. The match's end drops the slot.
static func collect_slot(
	world: World, controllers: Array[AiController], out: Array[Command], batch: AiBatch
) -> int:
	var lands: bool = lands_at(controllers, world.tick, batch.slot_mask)
	return batch.collect(out, world.match_end_tick > 0, lands)


## One tick of the lagged pipeline (ADR 0038 section 1, ADR 0065), called right before
## MatchLoop.step with the tick's list, which holds the human's Commands: collect_slot() first, then
## the controllers whose turn it is think on their views (built at their slot's start) and their
## Commands are kept in `batch` until the slot lands. A lone seat lands at the next tick. Returns
## how many controllers thought. `batch.usec` is the caller's to set. A thinking tick leaves
## `batch.pending` true.
static func lagged_tick(
	world: World, controllers: Array[AiController], out: Array[Command], batch: AiBatch
) -> int:
	collect_slot(world, controllers, out, batch)
	var thought: int = build_views(world, controllers, batch)
	batch.pending = thought > 0
	if thought > 0:
		think_turns(batch)
	return thought
