# B26 proof: the SKADET gas jet, born by DamageFx

Head 1053198df (branch claude/b26-gas-jet). Map: Kestrel Flats, own side, landscape 1280x720, match
paused 90 ticks after the hp is set to 55 % (SKADET). Nothing is added by hand: the jets and their
weak glow are born by `DamageFx` at the `dmg_gas` point of the building that `LifeClock.pick` names.

- `landscape-refinery-7-*` and `-8-*`: Oil Works (fossil refinery), jet from its sphere's gas point.
- `landscape-fossil_weld_shed-13-*`: Weld Shed, jet mirrored to the left (its gas point is left of the
  centre). The sheds and refineries whose pick is `damage` show smoke only, in the same frames.
- `-zoom100` and `-zoom200` are zoom 1 and 2.
- `tool/`: the capture scene and script (copy to `scenes/dev/` to run; the command is in the script).
