extends BuildingLayer
## The reference of `test_building_layer_same_state.gd` (row 211): `BuildingLayer` with
## `_refresh_shown` and `_note_stages` as they were before they walked a cached list and skipped
## what had not changed. Not a suite.


func _refresh_shown(snap: MatchSnapshot) -> void:
	_fog_version = _version_of(snap)
	var player: int = FogLayer.local_player_of(runner)
	var owners: PackedInt32Array = snap.owner
	var types: PackedInt32Array = snap.type_index
	var cur_x: PackedInt32Array = snap.pos_x
	var cur_y: PackedInt32Array = snap.pos_y
	var foot_w: PackedInt32Array = snap.type_foot_w
	var foot_h: PackedInt32Array = snap.type_foot_h
	var fog: FogGrid = snap.fog
	var counts: PackedInt32Array = fog.visible
	var base: int = (player - 1) * fog.cells
	var cols: int = fog.cols
	var all: bool = reveal_enemies or not FogLayer.covers(fog, player)
	for entry: Entry in _entries.values():
		var row: int = entry.row
		var shown: bool = all or owners[row] == player
		if not shown:
			var type: int = types[row]
			shown = any_cell_seen(
				counts, base, cols, footprint_at(cur_x[row], cur_y[row], foot_w[type], foot_h[type])
			)
		if shown != entry.shown:
			entry.shown = shown
			entry.node.visible = shown
			if shown:
				_stages.queue_stage(entry, snap, life.building_stage_percent)  # Its stage of now.
			if entry.shadow != null:
				entry.shadow.visible = shown and entry.shadow.region_rect.has_area()
		if shown and not entry.cleared:  # A building the player sees ends the smoke on its tiles.
			entry.cleared = true
			if _collapse.air != null:
				_collapse.air.end_crater_sources_on(entry.tiles)


func _note_stages(snap: MatchSnapshot, note: bool = true) -> void:
	_stages.follow(FogLayer.local_player_of(runner), _entry_list)
	var builds: PackedInt32Array = snap.build_left
	var hps: PackedInt32Array = snap.hp
	var types: PackedInt32Array = snap.type_index
	var max_hps: PackedInt32Array = snap.type_max_hp
	var owners: PackedInt32Array = snap.owner
	var lines: PackedInt32Array = life.building_stage_percent
	for id: int in _entries:
		var entry: Entry = _entries[id]
		var row: int = entry.row
		var raw: int = _stages.stage_at(entry, builds[row], hps[row], max_hps[types[row]], lines)
		if note and entry.shown and owners[row] != _stages._player:
			_stages._last_seen[id] = raw
