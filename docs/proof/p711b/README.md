# P711b proof: the mission's marks on the ground and the radar

Captured from the real battle scene (`scenes/main.tscn`) under xvfb (Godot Compatibility,
opengl3), a phone browser of 915x412 CSS px at device scale 2 (1830x824 landscape, 824x1830
portrait), tick 0, paused.

**FIXTURE:** no mission ships yet, so the scene plays the P701 test rig
(`tests/sim/mission/mission_rig.gd`, 16 x 16 open grass) with player 1's force moved to tile
(11, 12). The ACTIVE objective `collect` (DESTROY_ALL) names the area `yard` (tiles 9 to 11 by 9
to 10), so it is outlined: a light line with a dark edge, under the three enemy tanks standing in
it (the third one stands just past its edge). The ACTIVE `kill` (DESTROY_GROUP) names the power
plant, which the force sees, so it has the amber ring. The map is flat; the relief lift is proven
in `tests/view/test_mission_markers.gd`. The radar's border (a hollow light rectangle) is in the
scope at the top right.

- `p711b_landscape.png`, `p711b_portrait.png`.

`markers_shots.gd.txt` and `zz_shots.tscn.txt` are the capture script and its scene (copied to the
project root as `zz_locked_shots.gd` and `zz_shots.tscn` to run; never on the PR branch).
