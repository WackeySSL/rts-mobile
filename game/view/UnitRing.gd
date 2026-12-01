class_name UnitRing
extends Node2D
## The selection mark (UF2): the ticks Tick0..3 (east, south, west, north) of a 2:1 ground diamond,
## made with the Ring, kept through the pool and written by `RingSize.apply`, which keeps the
## atlas, frame, owner and dressed scales here. `radius` is the diamond's horizontal semi-axis.
## `UnitLayer.Ring` is this class.

const CORNERS: int = 4

var radius: float = 0.0
var unit: float = 1.0  ## World px of a dp.
var ticks: Array[Sprite2D] = []
var dress_scale: Array[Vector2] = [Vector2.ONE, Vector2.ONE, Vector2.ONE, Vector2.ONE]
var atlas: IsoAtlas = null
var frame: int = -1
var owner_id: int = -1


func _init() -> void:
	for corner: int in CORNERS:
		ticks.append(Sprite2D.new())
		ticks[corner].name = "Tick%d" % corner
		add_child(ticks[corner])
