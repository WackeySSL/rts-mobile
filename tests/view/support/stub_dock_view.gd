extends DockView
## A stand-in DockView for the pumping refineries (plan P804): `bay_busy` says yes for the building
## ids in `busy` and no for every other. Not a test suite; test_air_fx_pump.gd preloads it. It is a
## file of its own, not an inner class, because an inner class with a script base would name
## itself at run time.

var busy: PackedInt32Array = PackedInt32Array()


func bay_busy(building_id: int) -> bool:
	return busy.has(building_id)
