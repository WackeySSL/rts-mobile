# P708 proof: the Missions screen (FIXTURE catalog)

Captured from the real menu scene under xvfb (Godot Compatibility, opengl3), a phone browser of
915x412 CSS px at device scale 2 (1830x824 landscape, 824x1830 portrait), both side tabs.

**FIXTURE:** the shipped catalog has no missions until P714, so these shots use a crafted 6 + 6
catalog (`tests/meta/support/mission_fixture.gd`) with the ADR 0056 §19 titles from
`data/missions/text_en.tres`, and a save with c1m1 at 3 stars, c1m2 at 2 and c2m1 at 1.

- `p708_portrait_fossil.png`, `p708_landscape_fossil.png`: Ironward, 2/6: two DONE rows with
  stars, NEXT with PLAY ›, four LOCKED rows ("Win mission n first").
- `p708_portrait_renew.png`, `p708_landscape_renew.png`: Facet, 1/6.

The chapter hooks shown were approved by Michael exactly as written (2026-11-29).
`missions_shots.gd.txt` is the capture script (a dev scene, kept off the PR branch).
