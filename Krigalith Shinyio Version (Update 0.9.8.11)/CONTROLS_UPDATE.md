# Controls retained in Krigalith 0.9.9

These controls were introduced in 0.9.7 and are retained in 0.9.9. See
APPEARANCE_UPDATE.md for branding and Night mode, and MEMORY_FIX.md for
the lean worker, shared admission limit and memory safeguards added in 0.9.9.

## Install

Install the one new dependency, then replace **global.R**, **server.R** and
**ui.R** together from this ZIP and restart the app:

```r
install.packages("callr")
shiny::runApp("/path/to/your/app")
```

All runtime helpers and assets are embedded in the three R files. No www/ or
R/ folder is needed. Optional source folders and tests are for development.
The existing deployment selection remains sufficient after local testing:

```r
rsconnect::deployApp(
  appDir = "/path/to/your/app",
  appFiles = c("global.R", "server.R", "ui.R"),
  appName = "krigalith",
  appTitle = "Krigalith",
  account = "yakovaluph",
  server = "shinyapps.io"
)
```

## Requested additions

- **Stop analysis:** a red button below the new progress bar stops the current
  background R worker, discards its partial results and re-enables Run Analysis.
  The upload, columns and settings stay selected. The progress panel scrolls
  into view when a run starts. No full reset or app restart is needed.
- **File loaded box:** pale green with a dark green border and check icon,
  directly under the uploader. It shows **File loaded:** filename (rows ×
  columns) only after a successful import. Counts describe the imported table
  before model filtering or duplicate averaging. Spatial imports include their
  generated coordinate columns. Invalid files do not show a success badge.
- **Reset Values:** red, with a small trash icon on the left. It stops an
  active worker, clears the loaded table and badge, rebuilds the uploader and
  resets the existing form. Stop and Reset remain separate actions.
- **Full-screen map:** an expand/exit button joins the existing controls. Esc
  also exits. Native browser full screen is used when permitted; embedded
  viewers have a viewport-filling fallback. The same map instance retains its
  layers, zoom/pan, legends, point overlays, popups and Home control. A resize
  can round the map center within a pixel. Existing tile providers are retained.
- **Title disclaimer:** small text centered at the bottom explains both local
  and hosted use, as selected:

> This software uses mathematical and statistical methods and does not send uploaded data to AI services. Local sessions compute on your computer; hosted sessions compute on the hosting server. The app does not provide permanent data storage: session uploads and temporary analysis files are cleaned up when the session ends. Files you download remain on your device. Map basemaps use external tile services.

## Worker and session behavior

The previous synchronous calculation prevented Shiny from receiving Stop while
it was busy. Preparation, fitting, cross-validation and grid prediction now
run in a callr child process owned by the requesting session. By default only
one child analysis runs across sessions sharing the same main Shiny R process.
Other sessions receive a busy message and can retry without losing their
upload/settings. The child loads computation dependencies without reloading
the UI/reader stack. The main session polls progress and estimated memory
every 200 ms and can kill the child during compiled numerical code.
The bar describes analysis stages, not an elapsed-time estimate. R plot/widget
display and external map-tile loading follow the completed numerical analysis.

Repeated Run clicks do not queue workers. Changes to a model setting, selected
column, CRS or dataset cancel the old snapshot. Cancelled results are marked
for discard even if an OS kill request fails. EDA changes and map movement
retain their existing behavior. Closing the session also stops its worker.

Each job owns a private temporary directory (mode 0700 where supported) for
its data snapshot, results, progress and logs. Files are removed on completion,
cancellation or disconnect. callr argument/result files carry paths and
completion state; the data itself stays in the owned job directory. Process
cleanup and supervision are enabled. Shiny removes its upload directories at
session end. There is no permanent application database or automatic export.

Hosted use still involves the hosting server and its infrastructure. Session
end can follow a reconnection timeout rather than instant tab closure.
Downloaded files remain on the user's device. Temporary-file cleanup is not
a guarantee of forensic erasure or a statement about a host's own policies.
Allow additional memory for the child R process. The default 1,024 MiB
budget has a startup reserve and an automatic stop at 87.5% of the budget
using measured parent/worker RSS. This is a best-effort guard, not a strict
container memory limiter; see MEMORY_FIX.md. This release was checked on
Linux, not deployed to shinyapps.io or checked on Windows/macOS here.

## Where the code is

| File | Additions |
| --- | --- |
| ui.R | fileLoaded output, progress/stopAnalysis panel, reset icon/style, embedded control CSS/JS, title disclaimer |
| server.R | loadedUpload state, badge renderer, activeJob lifecycle/polling, cancellation, reset/disconnect cleanup and map hook |
| global.R | Worker lifecycle, shared admission gate, memory estimates, prediction batches and gsAddMapFullscreen |
| app_controls_source/ | Readable worker helpers, map_fullscreen.js, controls.css, controls.js and an optional rebuild helper |
| title_screen_source/intro.html | Editable title, developer/supervisor names, version and bottom disclaimer |
| title_screen_source/intro.css | Title layout, including phone and short landscape disclaimer positioning |
| tests/test_analysis_jobs.R | Real-worker parity, cancellation, isolation and cleanup checks |

The statistical models and gsPredict calculations are retained. Grid
prediction now runs in batches; the hull mask includes a one-micrometre
boundary tolerance to avoid CRS roundoff differences. Earlier testing exposed
two existing import issues: data.table::setnames mutated stored original labels,
and older terra rejected guessCRS. Names are now copied before renaming; older
terra reads actual GDAL CRS metadata instead of guessing a missing CRS from
extent. Empty CRS text is handled before sf parsing. Test-only corrections fix
Edmonton's UTM12 easting and ignore formula-response row names in value checks.

To edit the readable sources and re-embed them, run from the app folder:

```sh
python3 app_controls_source/rebuild.py
python3 title_screen_source/rebuild.py
```

Python is optional for maintenance; Shiny does not use it. Edit server.R
directly for server behavior, and restart the app after edits.

## Validation

`Rscript tests/run_checks.R` passes with R 4.5.0, gstat 2.1-6, callr 3.7.6,
Shiny 1.10.0 and Leaflet 2.2.3 on Linux. Checks cover uploads, labels, CRS,
all five kriging methods, model comparison, validation, masks and ggplot builds.
The deliberate invalid-EPSG check emits an expected PROJ warning.

Real-worker tests match a background result to a direct gsRun, check failure
propagation and temporary-file deletion, isolate two simultaneous workers,
and stop compiled BLAS work in about 0.01 seconds in this environment.
Isolation tests explicitly allow two workers; the production default remains
one shared active analysis. Batch/direct prediction checks cover OK, SK, UK,
IK and CK, plus the structured variogram families for single-variable methods.

Live Chromium/Shiny tests stop during 200×200-cell prediction using 3,000
samples, then complete a smaller run without restart. They verify upload and
settings retention, row/column counts and colors, native/fallback full screen,
Escape, overlays, zoom and Home, settings cancellation, red reset/trash icon,
badge clearing, re-upload after reset, and disconnect cleanup. No application
JavaScript errors occurred. Observed Stop response was about 0.12 seconds;
timings are observations, not performance guarantees. Title layout checks cover
phone portrait and short landscape sizes without Start/hint/footer overlap.
The 0.9.9 live checks also verify the shared slot is released after Stop and
both injected memory-refusal paths retain the upload/settings and connection.

Run a normal local upload/analysis before publishing to your own environment.
