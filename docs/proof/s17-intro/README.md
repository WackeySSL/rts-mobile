# s17 storyboard stills (proof only, never merged)

Mock-ups for the intro options of `docs/plans/2026-11-29-intro-and-video.md` (branch
`claude/s17-intro-video-plan`). The backgrounds are the real game: Curlew Crags, the computer on both
seats (Ironward against Facet, Hard, seed 7), rendered by Godot 4.7.2 Compatibility under xvfb with
the fog and HUD off. The text cards, panel frames and the menu column are drawn by the tool in the
game's own fonts (Roboto Condensed, Inter) and emblems; they are mock-ups, not the final screens.

Made with `scenes/dev/intro_storyboard.gd`:

    xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
      res://scenes/dev/intro_storyboard.tscn -- --out=<dir> --shape=wide
    # and --resolution 720x1280 --shape=tall for the portrait stills

| Option | Stills |
| --- | --- |
| A, in-engine sequence | `a1-highland`, `a2-ironward`, `a3-clash` (tagline card), `a4-clash-portrait` |
| B, story panels | `b1-panel-ironward` (landscape), `b2-panel-facet-portrait`, `b3-panel-choose` |
| C, live menu backdrop | `c1-live-menu`, `c2-live-menu-portrait` |

`contact-sheet-wide.png` and `contact-sheet-tall.png` put them side by side.

## Splash mock-ups (`splash/`)

Made with `scenes/dev/splash_mockups.gd` (1280x720 and 720x1280) over `k-keyart-render.png`, a
1600x1600 render from `intro_storyboard --shape=key` (both bases, the centre left open):

    xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
      res://scenes/dev/splash_mockups.tscn -- --out=<dir> --render=<k-keyart-render.png>

Every key-art mock is laid out with Cover (the boot splash's stretch mode 4). The title, the bar and
the wordmark sit in the centre square that every aspect keeps (`s-crop-safety.png`). The number at
the end of a frame's name is the load progress in per cent.

| Option | Frames |
| --- | --- |
| A, full-size key art | `s-a1-keyart-render-*` (our own game render), `s-a2-keyart-figma-*` (today's Figma AI menu backdrop, a stand-in for new key art) |
| B, short animation on the splash colour | `s-b-anim-*-15/55/95`: the icon's own layered tank drives along the bar |
| C, hybrid | `s-c-hybrid-*-00/30/85`: A's art drifting 2 %, with an artgen tank (hull only, the team triad set to Ironward orange) at the head of the bar |
| Crop check | `s-crop-safety.png`: what each aspect keeps of a square key art |
