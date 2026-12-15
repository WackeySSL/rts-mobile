extends RefCounted
## The flow-cache diagnostic of the balance summary (P1215-1b): the `flow_full_keys` of the match
## records (`SmokeCount.flow_full_keys`) summed and written as one markdown table. Report only.


## The flow-cache diagnostic over `matches` (P1215-1b, `SmokeCount.flow_full_keys`): slot-ticks of
## the full ticks by kind and by faction (a match's player number to its faction), the slot-ticks
## with one row and the rows on all of them. Empty when no match has a counted slot (an older
## report has no `flow_full_keys`).
static func build(matches: Array) -> Dictionary:
	var kinds: Dictionary[String, int] = {}
	var factions: Dictionary[String, int] = {}
	var slots: int = 0
	var lone: int = 0
	var rows: int = 0
	var near: int = 0
	var pocket: int = 0
	for record: Dictionary in matches:
		var keys: Dictionary = record.get("flow_full_keys", {})
		if keys.is_empty():
			continue
		var faction_of: Dictionary[String, String] = {}
		for player: Dictionary in record["players"]:
			faction_of[str(int(player["player"]))] = String(player["faction"])
		for kind: String in keys["kinds"]:
			kinds[kind] = int(kinds.get(kind, 0)) + int(keys["kinds"][kind])
			slots += int(keys["kinds"][kind])
		for player: String in keys["players"]:
			var faction: String = faction_of.get(player, "player %s" % player)
			factions[faction] = int(factions.get(faction, 0)) + int(keys["players"][player])
		lone += int(keys["lone"])
		rows += int(keys["rows"])
		near += int(keys.get("near", 0))
		pocket += int(keys.get("pocket", 0))
	if slots == 0:
		return {}
	return {
		"kinds": kinds,
		"factions": factions,
		"slots": slots,
		"lone": lone,
		"rows": rows,
		"near": near,
		"pocket": pocket,
	}


## The markdown of the flow-cache diagnostic: one table of the slot-ticks by kind and by faction,
## in per-mille of all of them, and a line with the lone share and the rows per slot.
static func append_lines(keys: Dictionary, lines: PackedStringArray) -> void:
	var slots: int = int(keys["slots"])
	lines.append("### Flow cache when full (diagnostic, P1215-1b)")
	lines.append("")
	lines.append("| Group | Key | Slot-ticks | Share |")
	lines.append("| --- | --- | --- | --- |")
	for group: String in ["kinds", "factions"]:
		var counts: Dictionary = keys[group]
		var names: Array = counts.keys()
		names.sort()
		for name: String in names:
			var count: int = int(counts[name])
			lines.append(_row([group.trim_suffix("s"), name, count, _per_mille(count, slots)]))
	lines.append("")
	(
		lines
		. append(
			(
				(
					"Slot-ticks with one row only: %d per-mille; with another goal of the same class"
					+ " within 2 tiles: %d per-mille; rows per slot: %.1f. A slot-tick is one slot of"
					+ " a tick in which every slot was referenced, by the most common kind (a working"
					+ " harvester is `harvest`, else the row's order) and owner of the rows on it."
					+ " Rows in a pocket (a ground region under 50 tiles, P1215-2): %d per-mille."
				)
				% [
					_per_mille(int(keys["lone"]), slots),
					_per_mille(int(keys.get("near", 0)), slots),
					float(keys["rows"]) / float(slots),
					_per_mille(int(keys.get("pocket", 0)), int(keys["rows"])),
				]
			)
		)
	)
	lines.append("")


static func _per_mille(part: int, whole: int) -> int:
	return 0 if whole <= 0 else (part * 1000 + whole / 2) / whole


## One table row of `cells` (as the summary's own).
static func _row(cells: Array) -> String:
	var texts: Array[String] = []
	for cell: Variant in cells:
		texts.append(str(cell))
	return "| %s |" % " | ".join(texts)
