# P656f2 measure-first shots (roads wider to scale) - not for merge

Real game, same rig. `kestrel-road-*`: Kestrel Flats (standard kit) with a straight road laid from
code down column 20 (`--lay-road=20`, a dev option of the capture tool; no shipped standard map has a
road). `heron-road-*`: Heron Fords at the ford. `before` = today's road, `after` = the first widening.

Measured: a tank's footprint radius is 0.40-0.45 tile (`data/units/*tank.tres`), so its hull is about
0.8-0.9 tile across, and the sprite with its tracks covers about 1.0-1.2 tiles on screen. Today's road
is 0.36 tile of asphalt with a 0.46 tile shoulder. `after`: 0.70 tile asphalt, 0.84 tile shoulder (the
most a road that stays in its own cell can take, with a strip of grass each side).

Result: twice as wide, but still narrower than a tank. A road a tank fits on with a margin needs two
cells side by side (see the proposal in the lead's message).
