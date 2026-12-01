# Look proof: B14, pre-rendered building frames resized without a dark rim — gate: Michael

Below bake scale 1.0 the atlas shrinks a pre-rendered (PNG) building frame. Today it uses a plain
Lanczos on straight alpha, which pulls the clear black texels around the building into its edge: a
dark rim, worst at the smallest scale. B14 resizes on premultiplied alpha (`ArtResize.lanczos`, as
the build cards already do). Proof only, not for merge.

Each file: the hull as the atlas packs it, in Ironward orange on grass, left to right
- bake scale 0.25: before | after (shown 4x, nearest);
- bake scale 0.5: before | after (2x, nearest);
- bake scale 1.0: before | after (1x): identical, nothing is resized at 1.0.

`b14-refinery-*.png` and `b14-vehicle_factory-*.png` (the Heavy Yard as it is on main, before P799b).
On the refinery's hull at 0.25 about 70 % of the edge texels were over 0.1 darker in luminance.
