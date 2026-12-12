# Attribution

A single place to record who made what. Only facts I could verify are asserted
here — anything I could not confirm is marked **provenance unknown** rather than
guessed at.

## Fonts

### Bundled

**Ubuntu** — `Ubuntu-R/B/I/BI.ttf` (used by `etched`, `etched-pianobar`,
`etched-weather`)

- © 2010 Canonical Ltd. · design by Dalton Maag
- **Ubuntu Font Licence 1.0** — verbatim text in
  [`etched/fonts/LICENSE-UFL-1.0.txt`](etched/fonts/LICENSE-UFL-1.0.txt)
- UFL 1.0 permits redistribution provided the copyright notice and licence
  travel with the files. Each `.ttf` carries the notice in its `name` table and
  the licence is bundled alongside, so both are satisfied.

### Not bundled

The fonts below are **linked, not shipped**: none carries a redistribution
grant, so bundling them in a public repository would be redistribution without
permission.

**DS-Digital** — by Dusit Supasawat (DS-Font, 1998)

- Shareware. Distributors list it as free for personal use; one index records
  `Commercial Use: No`.
- Its files' own `name` table reads:
  `Font Typeface: DS-Digital. Created by Dusit Supasawat , DS-Font 1998. All Rights Reserved`
- Obtain it from the author's listing: <https://www.dafont.com/ds-digital.font>

**Santana** — by Manfred Klein (2004)

- Used by `WindingRings` for its date line (the same font the original 2009
  widget used).
- Distributed as freeware via dafont; no redistribution grant was found, so it
  is linked rather than bundled. Obtain it from the author's listing:
  <https://www.dafont.com/santana.font>

**HOOGE 05_53 / 05_54 / 05_55** — by Craig Kroeger (eng) & Nikolay Dubina (rus)

- Used by `bionic`'s ring face. Family names in the copies inspected:
  `hooge 05_53`, `hooge 05_54`, `hooge 05_55 Cyr2`.
- Embedded notices, verbatim: `hoog0555_cyr2.ttf` reads
  `Copyright (c) Craig Kroeger (eng) & Nikolay Dubina (rus), 2001. All rights reserved.`;
  the other three files carried **no** copyright notice whatsoever.
- Obtain them from the designer's listing: <https://www.dafont.com/craig-kroeger.d840>
- ⚠️ That page lists the family as **Uni 05_x**. Whether it is the same files
  under a renamed family could not be verified — run `fc-list | grep -i 05_5`
  after installing and adjust the `F_RINGS` constant in `bionic/scripts/bionic.lua`
  if the family name differs.

Widgets reference fonts by family name only, so nothing breaks when a font is
absent — fontconfig substitutes a default face. `bionic` falls back to a plain
monospace dial if HOOGE is missing; `DejaVu Sans Mono` is the closest stand-in.

## Artwork & wallpapers

| File | Theme | Provenance |
| --- | --- | --- |
| `bionic/pix/bg_ORIGINAL-2010.png` | bionic | Original plate from **"Steel Conky by Mucas V2.0"** (2010) |
| `bionic/scripts/rings.lua` | bionic | `v1.0 by wlourf (08.08.2010)` — header preserved verbatim |
| `bionic/wallpapers/skyvictor79-alien-10211544_1920.jpg` | bionic | **skyvictor79**, via [Pixabay](https://pixabay.com) |
| `bionic/wallpapers/bionic.jpg` | bionic | provenance unknown — the author does not recall its source |
| `orrery-brass/wallpapers/ORRERY1-clean.png` | orrery-brass | Generated for this theme by the author with Google's image generator; watermark removed by the author |
| `etched/wallpapers/etched-obsidian-dark.png` | etched | provenance unknown — the author does not recall its source |
| `etched/wallpapers/tea-hd-wallpaper.jpg` | etched | provenance unknown — the author does not recall its source |
| `clockwork-alchemist/wallpapers/wallpaper-steampunk3.jpg` | clockwork-alchemist | Generated for this theme by the author with Google's image generator |
| `cyber-deck/wallpapers/Official_Cyberpunk_Control_Tower.jpg` | cyber family | AI-generated cyberpunk control-tower scene obtained from Google's image generator; the author sharpened a local copy for use as the desktop wallpaper |
| `WindingRings/wallpapers/wallhaven-d6pjk3.png` | WindingRings | AI-generated forest scene, uploaded to [wallhaven.cc](https://wallhaven.cc/w/d6pjk3) by **Alx**; the uploader provided no original source |
| `WindingRingsColor{,Pianobar}/wallpapers/ParisColorful.jpg` | WindingRingsColor · WindingRingsColorPianobar | provenance unknown — the author does not recall its source |
| `WindingRingsColor{,Pianobar}/wallpapers/IslandWarmEvening.jpg` | WindingRingsColor · WindingRingsColorPianobar | provenance unknown — the author does not recall its source |
| `Japan/wallpapers/BodhiWhiteGold.jpg` + `.edj` | Japan | Recreated/varied by the author from an old screenshot of the original E17 Japan theme |
| `Japan/wallpapers/BodhiPlatinum.jpg` + `.edj` | Japan | Recreated/varied by the author from an old screenshot of the original E17 Japan theme |
| `Japan/wallpapers/BodhiBronzeFade.jpg` + `.edj` | Japan | Recreated/varied by the author from an old screenshot of the original E17 Japan theme |
| `Japan/wallpapers/BodhiEbonyWood.jpg` + `.edj` | Japan | Recreated/varied by the author from an old screenshot of the original E17 Japan theme |
| `Japan/wallpapers/BodhiOakWood.jpg` + `.edj` | Japan | Recreated/varied by the author from an old screenshot of the original E17 Japan theme |
| `Harbor/wallpapers/BodhiSail.jpg` + `.edj` | Harbor | Supplied for this collection; original upstream source not verified |
| `Bodhi_Sail_Glass/wallpapers/BodhiSailStainedGlass.jpg` + `.edj` | Bodhi_Sail_Glass | Supplied for this package; original upstream source/provenance not verified |

Of the fifteen bundled wallpapers: three are AI-generated artwork the author
made for the theme they belong to, one is an AI-generated scene obtained via
wallhaven.cc (credited to its uploader **Alx**), one is credited to
**skyvictor79** via Pixabay, five are author-made recreations/variations
inspired by the original E17 Japan theme, and five have no known origin. If you
ever trace them, update this table — an honest "unknown" is better than a guess.
The Harbor `BodhiSail` wallpaper and Edje variant were supplied for this
collection; their original upstream source has not been verified.

Note on the cyber wallpaper: the file bundled here is the unmodified image as
downloaded. The copy actually set as the desktop background was run through a
sharpening pass locally for on-screen use; the sharpened variant is not included,
since it is a derived edit rather than the source artwork.

## Code

All Lua/Cairo rendering, widget layouts, configuration and packaging in this
repository are original work, except:

- **bionic** reimplements the well centres and sector-ring geometry of the
  original 2010 "Steel Conky" by Mucas / wlourf. The original plate artwork is
  preserved unmodified as `bg_ORIGINAL-2010.png`.
- **WindingRings** reimplements two classic 2009 Conky widgets by **Alison Pitt
  (londonali1010)**: the "Air Clock" glass clock face (itself modelled on KDE
  4.3's "Air" clock) and the "Ring" widget, drawn here as the alternating
  "winding" meters. Her 2009 sources credited in the originals are "Conky Widgets
  by londonali1010 (2009)" and "Air Clock by Alison Pitt (2009)". Those works were
  published on DeviantArt under
  [**CC BY-NC-SA 3.0**](https://creativecommons.org/licenses/by-nc-sa/3.0/)
  (Attribution-NonCommercial-ShareAlike). The Lua here is an independent
  single-file rewrite of the *design* (the clock face, the S-curve meter layout),
   not a copy of her code — but it is a derivative *of the design*, so **this
   theme is distributed under her CC BY-NC-SA 3.0 terms, not the repository's MIT
   licence.** See the licence note below. Reimplemented 2026 by **Wolvrik** in
   collaboration with AI assistants (Anthropic Claude and opencode Big Pickle).
- **WindingRingsColor** and **WindingRingsColorPianobar** continue that same
  londonali1010-derived design lineage. `WindingRingsColor` reuses the *Air Clock*
  glass face and the alternating "winding" meter layout on a colour field, with
  the accent sampled from a pywal palette (`~/.cache/wal/colors.json`). The
  Pianobar companion is a separate now-playing panel: it reads the shared status
  line written by the user's own `~/.config/pianobar-widget/` bridge
  (`pianobar_control.py`) and renders `~/.config/pianobar/coverArt.jpg`, caching
  a rounded copy through ImageMagick `convert`. Both reimplemented 2026 by
  **Wolvrik** in collaboration with AI assistants (Anthropic Claude and opencode
  Big Pickle), and both inherit the same licence terms for their Lua.
- **Japan** is a Bodhi/Moksha wallpaper-and-Conky collection inspired by the
  original E17 Japan theme; its wallpapers were recreated from an old screenshot
  (see the Wallpapers section above). The four Lua/Cairo configs are the author's
  own work. The bundled `pianobar_control.py` status bridge is shared with the
  author's wider Pianobar setup and was not written specifically for this
  collection.
- **Harbor** is a nautical Lua/Cairo and Python collection built for this
  repository. The renderers, fetchers, wrappers, and packaging are original work.
  Live AIS data is provided by Open Waters AIS
  (<https://openwaters.io/ais/>); weather and marine forecasts by Open-Meteo
  (<https://open-meteo.com/>); alerts and marine products by the US National
  Weather Service (<https://www.weather.gov/>). All three feeds are keyless.

- **Bodhi_Sail_Glass** is a small Lua/Cairo wallpaper-and-Conky package for
  Bodhi Linux / Moksha. The clock and Pianobar panel code and packaging are
  original work for this repository, created and tuned with AI assistance and
  tested by hand. The matching `BodhiSailStainedGlass` wallpaper/Edje files and
  screenshot were supplied for this package; their original upstream
  source/provenance has not been verified.

## Licence note — the WindingRings themes

The rest of this repository is released under the MIT licence (see
[`LICENSE`](LICENSE)). **`WindingRings/`, `WindingRingsColor/` and
`WindingRingsColorPianobar/` are the exceptions.** They reimplement or derive
from a design by Alison Pitt (londonali1010) published under
**[CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/)**
(Attribution-NonCommercial-ShareAlike 3.0), which is incompatible with MIT:

- **Attribution** — credit is given in the widget header and in the Code section
  above.
- **NonCommercial** — you may not use this theme commercially.
- **ShareAlike** — derivative works of it must also be released under
  CC BY-NC-SA 3.0.

If you need an MIT-licensed version, build a fresh layout rather than reusing
this one.

## Screenshots

Captured on Bodhi Linux / Moksha with Conky 1.12.2. Kept at full resolution; they
are not resized for the web.

`cyber-deck/CyberdeckFamily-10-03-2026.png` captures all three Cyber widgets
running at once against the bundled wallpaper, and stands in for separate
per-theme captures of `cyber-deck`, `cyber-radar` and `cyber-atc`.

`Harbor/screenshot.png` captures the full Harbor set running together over the
bundled `BodhiSail` wallpaper.

## Mars

- `Bodhi_Mars/wallpapers/BodhiMars.jpg` / `.edj`
  - Source/provenance: user-provided Bodhi/Mars wallpaper asset; exact upstream/original author record is unknown in this repo.
  - Included in this repo for use with the Mars Conky family.

- Mars weather/fetcher data sources used by `Bodhi_Mars/` scripts:
  - NASA/JPL-Caltech/CAB(CSIC-INTA) MEDA data via NASA PDS Atmospheres Node (Mars 2020 / Perseverance MEDA archive).
  - Sol Index API fallback: https://api.solindex.net/
  - NASA Mars 2020 raw image feed: https://mars.nasa.gov/

- Conky/Lua/Python widget code in `Bodhi_Mars/` is original to this repo's Mars family work (with AI assistance, as noted in package README), and is covered by the repo GPL-3.0 license.
