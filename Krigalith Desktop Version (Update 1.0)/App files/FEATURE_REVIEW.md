# Review of the Claude and Gemini scripts

Both supplied files are batch-analysis scripts for a particular Pb dataset;
neither is a drop-in Shiny component. Their useful ideas are implemented as
reusable, selected-column functions in this update.

| Area | Claude script | Gemini script | Integrated app behaviour |
| --- | --- | --- | --- |
| Exploratory plots | Raw/log histograms, sample map, pair-count sizing | Clear raw/log histograms and spatial scatter | Live histogram, density, count-by-column and spatial-scatter tabs; separate variogram pair-count plot |
| Variogram fitting | Data-driven starts; Sph/Exp/Gau/Mat comparison | automap-based automatic Sph/Exp/Gau selection | Multistart Sph/Exp/Gau/Mat/Ste comparison plus a nugget baseline; optional manual choice |
| Smoothness | Mat fitted, but excluded from cfg$select_from by default | No Mat comparison | Mat/Ste search over kappa 0.5, 1.5 and 2.5, with two initial ranges |
| Model checks | Model parameter table, weighted SSE and CV scores | Best-fit output from automap | Full comparison table, failed-fit reasons and fitting warnings; singular/invalid fits excluded |
| Cross-validation | Shared random folds, RMSE/MAE/ME, Q-Q and residual map | No validation section | Same deterministic random/spatial folds across candidates, observed/predicted, Q-Q, spatial residual plots and downloadable results |
| Validation refitting | Fits the variogram to the full dataset before calling krige.cv | Not present | Refits covariance parameters using training data in every fold; SK means are recomputed from training data |
| Duplicate coordinates | Drops repeated locations, retaining the first row | Averages duplicates | Averages co-located measurements before fitting or fold assignment, reports the count and does not jitter coordinates |
| Non-positive readings | Replaces non-positive values by half the smallest positive reading | Replaces zero values | Preserves readings. Raw is the default; optional log(1 + value) supports zeros and rejects negative data |
| Projection and units | Hard-coded ITM and km-to-m conversion | Hard-coded ITM and km-to-m conversion | Existing UTM/ITM/custom CRS controls retained; explicit table coordinate-scale selector |
| Prediction area | Masks by nearest-sample distance | Masks to convex hull | Choice of hull, bounding rectangle or maximum distance in metres; a full rectangular raster with NA outside the mask is retained |
| Prediction performance | Local nmax=40, optional batch parallelisation | Local nmax=40 | Adjustable local nmax, reproducible empirical/CV sample limits, and cached results; no automatic multicore worker launch on a Shiny server |
| Map views | Static prediction/uncertainty maps | Static prediction/uncertainty maps | Raster, predicted point scatter, observed sample points and SD layers on the existing interactive map, with the home button |
| Output | PDF/PNG, tables, GeoTIFFs, session info | PNG and Excel | Histogram PNG, model comparison CSV, held-out prediction CSV and full prediction-grid CSV |

## Statistical choices

- Model comparison is an aid, not a guarantee that a more complex family is
  better. A nugget-only baseline can win. Candidate fits must be finite,
  non-negative in sill, positive in structured range, and non-singular.
- CV-RMSE selection requires complete finite validation coverage, preventing
  a model from winning after predicting only the easiest held-out locations.
- Each fold removes held-out locations from the primary and secondary
  variables. Co-kriging refits the linear model of coregionalisation on its
  training data and uses co-located complete observations from the selected
  columns. It does not treat a secondary measurement at a held-out site as
  available unless the validation design were explicitly changed.
- Reported CV metrics are based on held-out predictions, but candidate choice
  and diagnostics share those folds. They are not an independent test-set
  estimate. Spatial folds are available for clustered surveys; random folds
  can give optimistic estimates for a new geographic region.
- For log1p models, expm1(prediction) is labelled a back-transformed median,
  not an unbiased mean. The SD and standardised residuals remain on the model
  scale. SK uses a training-data estimate of its mean, so its conditional
  kriging variance does not account for estimating that mean.
- Indicator kriging models the event value > threshold; the displayed linear
  predictions are clipped to [0,1]. Its CV RMSE is on the 0/1 indicator scale,
  not the original measurement scale.
- Directional variograms are a diagnostic; no anisotropy correction is fitted
  automatically. Model range parameters have family-specific meanings.

## Scope and compatibility

The current source bundle referenced an unattached R/variogram.R module and
contained literal placeholder branches for indicator/co-kriging. This package
bundles its geostatistical engine and plotting helpers in global.R and implements
those branches rather than leaving the placeholders in a shipped app. No
separate R/ source files are required by the three-file version.

Uploads, original column labels with safe internal names, UTM/ITM/EPSG
selectors, base-map choices, grid-resolution controls, Quick Preview and the
home/reset map button are retained. No Google-specific tile service is added:
the existing map is Leaflet with OpenStreetMap and Esri background choices.
The new scatter layers work on those backgrounds.

The supplied scripts' dataset-specific thresholds, output paths, 100/250m
grid choices, Pb labels, automatic zero substitution and all-core execution
are not copied into general app defaults.

## Sources consulted

- Supplied DED_PAV_Claude.R and DED_PAV_Gemini.R (read in full).
- https://r-spatial.github.io/gstat/reference/fit.variogram.html
- https://r-spatial.github.io/gstat/reference/krige.cv.html
- https://r-spatial.github.io/gstat/reference/fit.lmc.html
- https://rstudio.github.io/leaflet/articles/showhide.html
