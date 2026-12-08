# Krigalith 0.9.12 Shiny edition

This release removes the application's automatic RAM thresholds as requested:

- No startup RAM headroom rejection, 128 MiB startup reserve or 896 MiB gate.
- No automatic running-analysis cancellation based on measured RAM.
- The earlier krigalith.memoryBudgetMB option no longer controls this edition.

The manual red Stop button, cancellation when relevant settings/data change,
disconnect cleanup, shared one-analysis limit, lazy readers, lean worker and
2,000-cell prediction batches remain. The no-title-screen workspace, fonts,
logo, credits, Night mode, uploads, projections, statistics, maps and downloads
are retained. Numerical methods and defaults have not been changed.

Removing these app checks does not change the memory supplied by shinyapps.io.
If the instance exhausts its actual RAM, the host can still terminate it.

Changes are in app_controls_source/analysis_jobs.R (embedded in global.R),
the worker-polling observer in server.R, and the build label in
appearance_source/header.html (embedded in ui.R).

Replace global.R, server.R and ui.R together, then redeploy. The main screen
must show version 0.9.12 (Shiny edition). See README.md for console commands.

The R checks cover actual worker completion despite a legacy 1 MiB budget
option, canary guards that fail if invoked, numerical parity, Stop, isolation,
cleanup, uploads, projections, plots and batched prediction. Live checks also
exercise startup and continued analysis with QA-only legacy guard reports
above the old threshold; they do not allocate that reported amount of RAM.
These QA injections are absent from the delivered runtime files.
