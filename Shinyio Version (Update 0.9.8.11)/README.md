# Krigalith 0.9.12 — Shiny edition

This update removes the automatic startup RAM headroom gate and running RAM
cutoff. The manual Stop button remains. See THRESHOLD_REMOVAL.md for details.

This separate edition opens directly in the analysis workspace. It removes
the introductory title screen, Earth textures, star field, Start/Enter transition
and Three.js/WebGL animation code. The full 0.9.10 edition is kept separately.

The main logo, embedded professional font, heading, developer/supervisor
credits, Night mode and all analysis features are retained. The main header
shows **version 0.9.12 (Shiny edition)**. The privacy notice appears at the
bottom of the main workspace instead of on the removed title screen.

## Memory benefit

The title screen mainly adds assets and browser animation work. Removing it
reduces download size and initial R memory, but does not reduce the numerical
memory needed for kriging, validation, rasters or map rendering.

Earlier 0.9.11 measurements against 0.9.10 (the same no-title layout is retained):

| Measurement | Full edition | Shiny edition | Saved |
| --- | ---: | ---: | ---: |
| ui.R source | 2,146,631 bytes | 213,146 bytes | 1,933,485 bytes (90.1%) |
| ZIP of the three runtime R files | 1,565,332 bytes | 124,095 bytes | 1,441,237 bytes (92.1%) |
| Initial R-process RSS | 132.1 MiB | 121.3 MiB | 10.8 MiB |

The RAM comparison is the median of three fresh R processes per edition after
loading global.R, loading/rendering the UI and collecting garbage. It isolates
initial UI cost; it is not a measurement of a running analysis or a guarantee
of the same saving on shinyapps.io. About 11 MiB is roughly 1% of a 1,024 MiB
instance. Browser/GPU memory is separate from the hosting instance's RAM.

Readers still load on demand, the lean callr worker predicts in 2,000-cell
batches, one shared analysis runs per Shiny R process, and unused R objects
are collected before launching a worker. This release has no software RAM
budget, startup allowance or automatic memory cutoff. The legacy
krigalith.memoryBudgetMB option is no longer used. Hosting RAM limits still
apply and the host can terminate the app if its actual memory is exhausted.

## Retained capabilities

- CSV/TXT, Excel, ASCII tables/grids, TIFF/GeoTIFF, flat XML and point GeoJSON
  imports, original column labels, green file-loaded summary and red Reset.
- Longitude/latitude, all 60 WGS84 UTM zones in both hemispheres, the supported
  NAD83/ETRS89 UTM presets, ITM, other listed projections and custom EPSG codes.
- Ordinary, simple, universal, indicator and co-kriging; raw/log1p choices;
  all variogram families, model comparison and validation settings.
- Histogram, density, count, variogram/pair-count/directional plots,
  cross-validation diagnostics, spatial scatter and Voronoi diagram.
- Kriging/uncertainty plots, interactive map surfaces, observed/predicted
  point overlays, basemaps, Home, full-screen/exit/Escape and downloads.
- Responsive layout, Night mode, one boolean display preference, red Stop,
  rerun without restart and worker/session temporary-file cleanup.

No statistical default, sampling cap, grid resolution or calculation has been
changed for this edition. The R numerical, upload, projection, theme, worker
and threshold-removal checks are included in tests/ and the three check_*.R files.

The complete R checks and live browser checks passed locally. The live tests
verify immediate workspace access, retained font/privacy notice, Stop/rerun,
shared admission, settings cancellation, method-relevant IK/CK cancellation,
Night mode, map controls/layers, reset and disconnect cleanup. Dedicated tests
also verify completion despite legacy startup/runtime reports above the old
RAM threshold. The preceding 0.9.11 edition completed CSV → Excel → CSV uploads
with automatic model comparison, cross-validation, maps and downloads; that
numerical/import code is retained. Hosting deployment has not been run here;
test your actual data after publishing.

## Install and publish

Extract this ZIP into its own folder. Keep **global.R**, **server.R** and
**ui.R** together. All runtime code and assets are embedded in those files;
no separate R/ or www/ folder is needed. It uses the same dependencies as
0.9.10 and adds no new package.

For local use:

```r
shiny::runApp("/path/to/krigalith-shiny-edition")
```

To update the existing hosted Krigalith app, run this and select **global.R
from this extracted Shiny-edition folder**:

```r
app_dir <- dirname(file.choose())
stopifnot(all(file.exists(file.path(app_dir, c("global.R", "server.R", "ui.R")))))
rsconnect::deployApp(
  appDir = app_dir,
  appFiles = c("global.R", "server.R", "ui.R"),
  appName = "krigalith",
  appTitle = "Krigalith",
  account = "yakovaluph",
  server = "shinyapps.io",
  forceUpdate = TRUE
)
```

This uses the already registered account and updates that existing deployment.
After publishing, the app should open directly and show the Shiny-edition
build label. Keep credentials outside the app files. Verify the configured
instance size is Large (1,024 MB), then test your datasets. Removing the title
screen does not make every large calculation fit within 1 GB.

## Editing and checks

| Change | Location |
| --- | --- |
| Main title, version, names | appearance_source/header.html, embedded in ui.R |
| Logo | appearance_source/logo.svg, embedded in ui.R |
| Night mode and main layout | appearance_source/appearance.css and appearance.js |
| Font data and main-screen privacy footer | ui.R |
| Stop, shared analysis slot and batching | app_controls_source/analysis_jobs.R, embedded in global.R |
| Reactive state, plots, maps and downloads | server.R |
| Imports, CRS controls and statistical engine | global.R |

Optional maintenance commands, run from this folder:

```sh
python3 appearance_source/rebuild.py
python3 app_controls_source/rebuild.py
Rscript tests/run_checks.R
```

Python is needed only for source maintenance, not the app or its deployment.
The title-screen source/rebuild helper and Earth/Three.js licenses are omitted
because this edition contains none of those assets. The font's license is
retained in LICENSES/Space_Grotesk_OFL.txt. FEATURE_REVIEW.md documents the
earlier statistical feature choices.
