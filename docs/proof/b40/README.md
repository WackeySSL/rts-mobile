# B40 proof: no dock snap on a ring tile

`crop-landscape-zoom100-blocked-dock.png`: landscape, zoom 1, Ironward. On the left is main
8b477d7a0, on the right B40 d51e4d2ca, both 400 ms into UNLOAD.

The fixture is `tools/capture/dock_capture.tscn -- --block`, which changes the tool on this branch
only. It turns the refinery's dock tile (green scrub here) into the first terrain the tanker
cannot cross, so P697e unloads the tanker on the first passable ring tile.

- **Before:** the rig slides toward the blocked bay and turns side-on to the wall. The arm swings
  out and drops its hose, though the tanker stands on another tile.
- **After:** the tanker unloads where the sim has it, keeps its heading, and the arm stays folded.
  An open dock looks as before (`test_dock_view.gd`).
