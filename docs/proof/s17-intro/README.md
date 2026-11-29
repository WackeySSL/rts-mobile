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
