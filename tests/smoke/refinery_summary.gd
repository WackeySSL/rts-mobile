extends RefCounted
## The refinery block of the balance summary (plan row 210 follow-up): the `refinery_ticks` of the
## match records (`SmokeCount`) summed into one markdown line. Report only.


## Over `matches`: `first_done` (each player-match's earliest finished refinery tick, one entry
## per player-match that finished one), `none_done` (player-matches that placed one and finished
## none), `placed` (refineries placed) and `sites` (still a site at match end, `done` -1). Empty
## when no record has `refinery_ticks` (an older report) or none was placed.
static func build(matches: Array) -> Dictionary:
	var first_done: Array[int] = []
	var none_done: int = 0
	var placed: int = 0
	var sites: int = 0
	for record: Dictionary in matches:
		for player: Dictionary in record.get("players", []):
			var ticks: Dictionary = player.get("refinery_ticks", {})
			var done: Array = ticks.get("done", [])
			if done.is_empty():
				continue
			placed += done.size()
			var first: int = -1
			for tick: Variant in done:
				var at: int = int(tick)
				sites += int(at == -1)
				if at >= 0 and (first < 0 or at < first):
					first = at
			if first >= 0:
				first_done.append(first)
			else:
				none_done += 1
	if placed == 0:
		return {}
	first_done.sort()
	return {"first_done": first_done, "none_done": none_done, "placed": placed, "sites": sites}


## The markdown of `refineries` (`build`): one line, the median first-done tick (and minutes at
## 15 ticks a second) and the share of refineries still a site at match end. Nothing when empty.
static func append_lines(refineries: Dictionary, lines: PackedStringArray) -> void:
	if refineries.is_empty():
		return
	var first: Array = refineries["first_done"]
	var median: int = int(first[(first.size() - 1) / 2]) if not first.is_empty() else -1
	var placed: int = int(refineries["placed"])
	(
		lines
		. append(
			(
				(
					"Refineries: first one done at tick %d (median of %d player-matches; %d finished"
					+ " none); %d of %d placed still a site at match end (%d per-mille)."
				)
				% [
					median,
					first.size(),
					int(refineries["none_done"]),
					int(refineries["sites"]),
					placed,
					(int(refineries["sites"]) * 1000 + placed / 2) / placed,
				]
			)
		)
	)
	lines.append("")
