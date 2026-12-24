# Krigalith Full 1.0.1 application code

Use this folder as a unit. The desktop launcher sets its working directory here before starting Shiny. Keep global.R, ui.R, server.R, volume/, www/, examples/ and LICENSES/ together. The background process also loads the volume code using these paths. The hosted 2D application is maintained separately.

For local development in an R installation with the required dependencies, open this directory and run `shiny::runApp(".", host = "127.0.0.1")`. The desktop build includes its own R environment. See the project README for packaging and tests. The guide one directory up covers the 3D workflow.

The File menu and live monitor run in the desktop shell. Running Shiny directly in a browser leaves these desktop controls out.

## Maintenance

- global.R contains the upload readers, common analysis logic, plots and background-job helpers. It loads volume/engine.R and volume/panel.R. Edit those files directly for volume changes.
- ui.R and server.R connect the 2D and 3D modes. The viewer files in www/ are loaded directly. The external Google API is optional.
- The *_source folders contain editable originals of the embedded header, welcome screen, themes and job controls. After changing one of these folders, run its rebuild.py with Python 3 to refresh the embedded parts of ui.R or global.R. Python is only used for maintenance.
- To regenerate the synthetic CSV from this directory, run `Rscript examples/make_demo.R`. This overwrites the bundled example.
- Run `Rscript tests/run_checks.R` after edits. The optional large test is separate to keep routine checks small. Confirm the viewer and Stop button manually after changing the interface.

## 2D workflow

Upload a table, supported point file or raster. Choose coordinates, units, source projection and measurement. Inspect the histogram, density and count plots. The modelling transform is separate from the exploratory display. Comparing models by cross-validation error requires validation to be enabled. A preview skips prediction. After analysis, inspect the model comparison and held-out predictions. The map can show observed samples, predictions or the raster. Use the reset-view control to return to the analysis area.

Model selection uses the same validation folds as the diagnostics. For an unbiased post-selection estimate, reserve an independent test dataset. A horizontal mask controls which grid points receive predictions. Online basemap imagery can fail independently of the numerical analysis.
