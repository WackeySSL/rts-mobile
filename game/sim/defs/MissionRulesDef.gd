class_name MissionRulesDef
extends Resource
## The sim part of a mission (ADR 0056 section 1), `ScenarioDef.mission`. WorldLoad copies it into
## the World's int tables at load (MissionLoad) when MissionRules.problems finds nothing; the sim
## never keeps the Resource. The captive sites joined it with P720 and the items with P722; the
## routes join it with P725.

## Structural bounds of ADR 0056 sections 3, 5 and 10 (MissionRules checks them), not balance.
const AREAS_MAX: int = 12
const GROUPS_MAX: int = 16
const MEMBERS_MAX: int = 64
const FLAGS_MAX: int = 16
const VISIT_AREAS_MAX: int = 8
const MESSAGE_RING: int = 4
const CHECK_PERIOD_MAX: int = 15
const SITES_MAX: int = 4
const ITEMS_MAX: int = 8
## A PLANT objective's targets: the members of its group (one plant count each).
const PLANT_TARGETS_MAX: int = 4
## A CLAIM objective's targets: the members of its neutral group (one claim count each).
const CLAIM_TARGETS_MAX: int = 8
const ROUTES_MAX: int = 8
const ROUTE_TILES_MAX: int = 8

## Conditions are checked every this many ticks, 1..15.
@export var check_period_ticks: int = 5
@export var areas: Array[MissionAreaDef] = []
@export var groups: Array[MissionGroupDef] = []
@export var captives: Array[MissionCaptiveDef] = []
@export var objectives: Array[MissionObjectiveDef] = []
@export var triggers: Array[MissionTriggerDef] = []
@export var items: Array[MissionItemDef] = []
## The convoys' routes (P725).
@export var routes: Array[MissionRouteDef] = []
## Text keys; a MESSAGE action names one by index. The view reads them, the sim only the index.
@export var messages: Array[StringName] = []
## Entry `i` forbids type `forbidden_types[i]` to player `forbidden_players[i]` at the start.
@export var forbidden_players: PackedInt32Array = PackedInt32Array()
@export var forbidden_types: Array[StringName] = []
