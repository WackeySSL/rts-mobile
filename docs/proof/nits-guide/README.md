# Proof shots: guide nits (claude/nits-guide)

Captured from the real main scene with the chain rig, Compatibility renderer under xvfb, at the
`web_tablet` profiles (screen scale 2.0: 2048x1536 landscape, 1536x2048 portrait). Each PNG is
quantized to 256 colours. "before" is origin/main's `GuideHintPlan.gd` and `basics.tres`; "after"
is this branch.

- `box-*`: the basics `box` beat at zoom 1.5, which is where the zoom beat leaves the camera.
  Before, the 140x100 dp box cuts the right-hand squad and the bottom squad. After, the 200x150 dp
  box surrounds all four.
- `edge-corner-*`: a staged shot. It is the same beat on a mid-map tile, with the camera placed so
  that the tile sits 24 dp from the bottom-right corner. Both before and after turn the box round
  (up and left), so the only difference in the shot is the box size. The `_fit_travel` change
  shows only for a drag that runs along an edge with its tip in the ring band, or for a very thin
  safe rect (see `tests/ui/tutorial/test_guide_hint_travel.gd`). No shipped beat hits that case:
  the only anchored drag or box in the lessons is `basics/box`, and the pan beat's drag is placed
  freely, so the camera can never put it in that band.
