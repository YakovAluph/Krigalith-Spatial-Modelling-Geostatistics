# Krigalith 0.9.8

This release corrects the developer name to Yakov Aluph, updates the build to
0.9.8, and adds the Krigalith logo/header, main-screen credits and Night mode.
See [APPEARANCE_UPDATE.md](APPEARANCE_UPDATE.md) for the changes and editing
locations. The earlier Stop, upload summary, red reset, full-screen map and
title disclaimer are retained; see [CONTROLS_UPDATE.md](CONTROLS_UPDATE.md).
All runtime helpers and assets are embedded in the three R files.

## Install

Copy global.R, server.R and ui.R into the same app folder and replace the
corresponding files together. Restart the app after copying them. The engine
and plotting helpers are bundled in global.R; no separate R/ folder or module
source paths are required. Existing files in your R/ folder do not need to be
deleted. This fixes the missing R/geostats_engine.R startup error without
changing the implemented modelling or plotting functions.

No new R packages are needed beyond the previous controls update. Keep
**callr** installed for cancellable analysis; if it is not installed yet:

```r
install.packages("callr")
```

The full dependency set is:

```r
install.packages(c(
  "shiny", "shinythemes", "shinyjs", "gstat", "sp", "ggplot2", "leaflet",
  "raster", "terra", "sf", "xml2", "data.table", "dplyr", "DT", "readxl",
  "deldir", "callr"
))
shiny::runApp("/path/to/your/app")
```

deldir is used only for the retained Voronoi diagram. htmlwidgets/htmltools are
already dependencies of the UI/map packages. No automap, stars, patchwork,
writexl or ragg installation is required for these additions.

## Workflow

1. Upload a file. Its filename and imported row/column counts appear in the
   green box. Choose X, Y and a numeric measurement.
2. Choose the correct coordinate system and table coordinate units.
3. Explore the live histogram, density and count plots. Raw/log1p/both applies
   to exploration only; the modelling transformation is a separate choice.
4. Select a manual variogram or Compare models automatically. CV RMSE is the
   default comparison criterion; weighted variogram fit error is also offered.
5. Press Run Analysis. The red Stop analysis button below the progress bar
   stops the current worker and retains the upload/settings. Open Variogram, Cross-validation, Kriging Prediction
   and Spatial scatter. The model table includes the selected model, nugget,
   partial sill, range, kappa, weighted SSE and validation metrics.
6. On the interactive map, toggle Predicted point scatter or Observed samples
   in the layer control. You can hide the surface or compare it with the
   uncertainty layer. The home button returns to the original view. Expand
   enters/exits full screen, and Esc also exits.

For the DED_PAV dataset, both supplied scripts document X/Y as ITM kilometres.
Use Easting/Northing -> Irish Transverse Mercator (EPSG:2157), and select
Kilometres; convert to metres. Keep the measurement column's original label;
the existing name-repair fix remains in place. Choose a log1p transformation
only if that is appropriate for the question being studied.

## Plot definitions

- Histogram: counts in measurement bins, optionally alongside log1p values.
- Density: kernel density estimate; needs at least two distinct finite values.
- Count plot: counts for a chosen uploaded column. Numeric columns with more
  than 20 distinct values are grouped into intervals. Other columns show the
  20 most frequent categories plus a combined remainder; missing values are
  reported separately. These are counts of uploaded rows before location
  averaging. The Variogram tab separately plots sample-pair counts per lag.
- Spatial scatter: observed measurements at their actual prepared coordinates.
  The map also offers predicted grid-point scatter, separately labelled.
- Cross-validation: observed versus held-out prediction, model-scale residual
  Q-Q plot, and spatial residual plot. RMSE, MAE, mean error, z-score mean and
  variance, and finite-prediction coverage are reported.
- Uncertainty: conditional kriging standard deviation, on the model scale.
  It is not a complete uncertainty budget or automatically a confidence band.

## Model fitting and performance

Open Model fitting and validation settings to change neighbours, empirical
sample size, lag bins, cutoff fraction, folds, scored-location cap, seed and
prediction mask. Defaults use up to 1,500 locations for variograms, score up
to 500 held-out locations using 5 folds, and use at most 40 neighbours for
each prediction. Remaining observations still contribute to training/final
predictions; the sample cap is not a silent reduction of the source data.

Candidate families are Spherical, Exponential, Gaussian, Matern, Stein Matern
and a nugget baseline. Structured fits try two initial range values. Matern
families search kappa 0.5, 1.5 and 2.5. Fits with singular or invalid parameters
are excluded and shown with a reason. Warnings from attempted fits are kept.
Automatic CV-RMSE selection requires cross-validation to be enabled. It does
not silently fall back to weighted fit error when validation fails.

Each validation fold refits its empirical variogram and model from training
observations. The same folds and scored sites are used for each candidate.
SK recomputes its mean; CK refits its LMC using both training variables.
Duplicate locations are averaged before fold assignment. Spatial-cluster
folds are available for geographically separated holdouts. Selection uses the
same folds as the diagnostic plots; use a separate independent test dataset
if an unbiased post-selection performance estimate is needed.

Quick Preview skips grid prediction but still performs the requested model
comparison and validation. More locations, folds, candidate models and grid
cells take longer. Each running analysis uses one background R process managed
by callr; the main Shiny session remains responsive. Stop terminates that
session's worker. Model/input changes stop an active snapshot and clear its
results until Run Analysis is pressed again. Panning/zooming, map-layer toggles
and EDA changes do not rerun kriging. Allow memory capacity for one additional
R process per concurrently running analysis when hosting the app.

Prediction masks retain a complete regular grid with NA outside the chosen
area. Distance masks use metres via a local metric geometry; fitting still
uses the selected source CRS. With geographic source coordinates, gstat
uses great-circle lag distances in kilometres; projected lag distances use
the CRS's units. Use an appropriate projected system for a local survey when
its source coordinates are projected.

The map's optional point layers display at most 10,000 observed/predicted
locations for browser responsiveness, with the exact displayed counts shown.
The raster and downloadable prediction grid retain all prediction cells.

## Downloads

- Histogram: PNG at 300 dpi.
- Model comparison: CSV, including failed fits/warnings and selection status.
- Validation: CSV of held-out observed values, predictions, residuals, variance,
  z-scores, fold IDs and original prepared row indices, in source coordinates.
- Prediction grid: CSV with source coordinates, model prediction/variance,
  display prediction, SD, source CRS definition, transformation and method.

## Code layout

| File | Responsibility |
| --- | --- |
| global.R | Package imports, upload readers, column labels, CRS selectors, bundled engine/plots, cancellable job helpers and full-screen map hook |
| ui.R | Title screen, upload/projection/model controls, file summary, progress/Stop panel and reset styling |
| server.R | Per-session worker lifecycle, reactive state, plots, map layers, reset/upload state and downloads |
| appearance_source/ | Readable main header/logo, Night-mode CSS/JavaScript, display-only plot styling and optional rebuild helper |
| FEATURE_REVIEW.md | Comparison of the supplied scripts and integration decisions |

## Validation status

The R reader, column-name, projection, numerical engine, plot and background
job checks pass with R 4.5.0, gstat 2.1-6 and callr 3.7.6 on Linux. Live Shiny
browser checks cover Stop during high-resolution prediction, rerunning without
restart, settings cancellation, upload summaries, reset, full-screen map/Home/
layers, and disconnect cleanup. See CONTROLS_UPDATE.md for scope and limits.

On your machine, run from the app directory:

```sh
Rscript tests/run_checks.R
```

The tests cover the earlier readers/projections/name fix, duplicate averaging,
coordinate scaling, transformations, deterministic folds, disjoint held-out
locations, refitting per fold, all five kriging methods, model comparison,
masking, category counts and plot construction. The included synthetic-data
test is a regression check, not a statistical benchmark of real data.

Then run the app with DED_PAV.xlsx and check every new tab, switch the model
manually, enable spatial folds, choose each map layer, pan/zoom/reset, and run
a different dataset. Also check Quick Preview, Reset Values, invalid input,
and negative-valued data in Raw mode.

## Why the earlier startup failed

The modular release called source(file.path("R", "geostats_engine.R")) and the
matching geostats_plots.R file. These are paths relative to the process working
directory. The error means the engine file was absent from that location: the
R/ folder may not have been copied, the ZIP may still have been compressed, or
the app may have been launched from a different directory. The three-file
release removes both source calls. It relies on Shiny loading global.R before
ui.R and server.R, as with the earlier versions of your app.
