class_name MapSpec
extends RefCounted
## What a generated map is made from (ADR 0055 section 12): the generator version, the map seed
## (separate from the match seed), the landscape type, the size in tiles and the player count.
## The same spec and the same preset data give the same map, byte for byte.

var version: int = 0
var map_seed: int = 0
var type: StringName = &""
var size: int = 0
var players: int = 2


static func make(version_in: int, seed_in: int, type_in: StringName, size_in: int) -> MapSpec:
	var spec: MapSpec = MapSpec.new()
	spec.version = version_in
	spec.map_seed = seed_in
	spec.type = type_in
	spec.size = size_in
	return spec
