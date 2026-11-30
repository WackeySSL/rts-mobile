# P711a proof: the build drawer's LOCKED card for a mission-forbidden type

Captured from the real battle scene (`scenes/main.tscn`) under xvfb (Godot Compatibility,
opengl3), a phone browser of 915x412 CSS px at device scale 2 (1830x824 landscape, 824x1830
portrait), the Structures and the Vehicles tab.

**FIXTURE:** no mission ships yet, so the drawer reads a crafted World
(`tests/ui/support/sidebar_world.gd`) with the base owned and two types forbidden to player 1 in
`mission_allowed`, as a mission's `forbidden` list (or an ALLOW 0) does: the Redoubt (Structures)
and the Bullhead (Vehicles). The battle scene's own match is paused behind it, so the top bar
shows that match's credits (2000), not the fixture's.

- `p711a_landscape_structures.png`, `p711a_portrait_structures.png`: the Redoubt card LOCKED (the
  padlock seal, the dimmed card and the word LOCKED on the sash), beside available cards.
- `p711a_landscape_vehicles.png`, `p711a_portrait_vehicles.png`: the Bullhead card LOCKED.

`locked_shots.gd.txt` and `zz_shots.tscn.txt` are the capture script and its scene (copied to the
project root as `zz_locked_shots.gd` and `zz_shots.tscn` to run; never on the PR branch).
