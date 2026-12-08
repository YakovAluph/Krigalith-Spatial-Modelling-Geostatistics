# Krigalith appearance retained in 0.9.9

The visual changes below were introduced in 0.9.8. This release retains them,
with version 0.9.9 displayed on both screens. See MEMORY_FIX.md for the current
release's computation and hosting changes.

Replace **global.R**, **server.R** and **ui.R** together and restart the app.
No additional R packages are needed beyond the previous controls build.
The same three-file shinyapps.io deployment remains sufficient. Keep callr
installed for the retained Stop analysis feature.

## Requested changes

- Title-screen credit corrected to **Yakov Aluph**; current build is **0.9.9**.
- Main heading changed to **Krigalith: Spatial Modelling & Geostatistics.**
- The original geological-layers logo is placed to the left of the heading,
  using the same vector paths as the title screen and supplied reference.
- Main-screen top-right metadata shows `version 0.9.9`,
  `Lead developer: Yakov Aluph` and `Supervisor: Ashok Krishnamurthy`.
- A **Night mode** switch sits immediately underneath the metadata. It changes
  the page, sidebar, fields/dropdowns, labels/help text, tabs, upload badge,
  progress panel, data tables, plots, legends, map controls and popups.

The header adapts to narrow screens. The main heading and logo stay together;
the credits and switch wrap underneath and align right on phones. The title
screen retains its space/Earth styling and the existing bottom disclaimer.

## Night mode behavior

The first visit follows the browser/system color preference. A manual switch
is remembered in browser local storage as one boolean preference under
`krigalith:night-mode`. Uploaded rows, values, coordinates and results are not
stored there. If preference storage is unavailable, the switch still works for
the current page. Reset Values leaves the display preference alone.

Plots are redrawn with a dark background and lighter text, gridlines and fixed
annotation colors. Histograms/variograms use brighter fixed colors for
readability. Numeric statistics, prediction values and continuous scientific
palettes are preserved. Existing downloadable histogram exports retain a
light background suitable for reports. No global ggplot theme is changed.

Night mode is deliberately absent from the analysis settings/snapshot. It
does not clear results, cancel a worker or rerun kriging. The data-table
widgets and map are retained while their presentation changes.

The map includes a **Night map** basemap (CARTO Dark Matter). Night mode changes
Roadmap to Night map, and switches that basemap back when Night mode is turned
off. Explicit Satellite or Topography selections are respected. Layers,
overlays, zoom/pan, Home and full-screen enter/exit remain available. Map
control colors change without applying an image filter to the kriging data.

The existing Stop button and red Reset Values button retain their red styling
in both display modes. Keyboard focus styles and reduced-motion preferences
are supported.

## Editable source locations

| Change | Readable source | Runtime file |
| --- | --- | --- |
| Main heading, build and credits | appearance_source/header.html | ui.R |
| Main logo | appearance_source/logo.svg | ui.R |
| Main layout and day/night colors | appearance_source/appearance.css | ui.R |
| Theme preference, switch and map appearance | appearance_source/appearance.js | ui.R |
| Dark plot presentation | appearance_source/plot_theme.R | global.R |
| Plot redraws, Voronoi colors and Night map provider | server.R | server.R |
| Title-screen build/name | title_screen_source/intro.html | ui.R |
| Title-screen layout/disclaimer | title_screen_source/intro.css | ui.R |

Edit both header.html and intro.html when changing a name or build on both
screens. To re-embed editable sources, run from the app directory:

```sh
python3 appearance_source/rebuild.py
python3 app_controls_source/rebuild.py
python3 title_screen_source/rebuild.py
```

Python is optional for maintenance. The running Shiny app does not load the
source folders or require Python. Fonts, logo, Earth textures and display
styles/scripts remain embedded in ui.R. The numerical engine, job helpers,
map hook and plot presentation helpers remain bundled in global.R.

The standalone appearance preview demonstrates the title screen, main header
and Night-mode switch. It contains an explicit preview explanation, not the
analysis application; use the R files for real analysis.

## Validation

`Rscript tests/run_checks.R` covers uploads, labels, CRS, numerical methods,
cross-validation, plots, process cancellation/cleanup and display-only theme
invariants. The appearance tests verify that histogram statistics and mapped
prediction/uncertainty colors remain identical and the original plot object
is not mutated by a dark display copy.

Live Shiny/browser checks verify branding, the switch, field/badge/table
colors, rendered dark ggplot and Voronoi images, retained results and identical
prediction downloads across themes, automatic Night map selection, preserved
manual basemaps and full-screen/Home/overlay behavior. The prior cancellation,
reset, re-upload and disconnect checks remain in the validation workflow.

The environment used R 4.5.0, ggplot2 3.5.1, Shiny 1.10.0, Leaflet 2.2.3,
gstat 2.1-6 and callr 3.7.6 on Linux. Hosting deployment and Windows/macOS
behavior have not been executed here. Run a normal local upload/analysis
before publishing on your chosen platform.
