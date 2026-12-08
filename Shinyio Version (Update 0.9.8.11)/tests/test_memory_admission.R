# This edition starts real workers without app-enforced RAM thresholds.
source("global.R")
local({
  old <- options(krigalith.memoryBudgetMB = 1, krigalith.maxConcurrentAnalyses = 1L)
  on.exit(options(old), add = TRUE)
  # Canary legacy guards: the startup/polling paths must not call these.
  legacy <- c("gsMemoryBudgetMB", "gsAppMemoryMB", "gsJobMemoryStatus")
  stopifnot(!any(vapply(legacy, exists, logical(1), envir = .GlobalEnv, inherits = FALSE)))
  for (name in legacy) assign(name, function(...) stop("Removed memory guard was called."), .GlobalEnv)
  on.exit(rm(list = legacy, envir = .GlobalEnv), add = TRUE)
  set.seed(14)
  data <- expand.grid(X = seq(600, 603, length.out = 12), Y = seq(750, 753, length.out = 12))
  data$value <- sin(data$X) + cos(data$Y) + rnorm(nrow(data), 0, .1)
  snapshot <- list(data = normalizeUploadColumnNames(data),
    prepare = list(xcol = "X", ycol = "Y", valcol = "value", crs_wkt = sf::st_crs(2157)$wkt,
      scale = 1000, threshold = 0, secondary = NULL),
    cfg = list(method = "OK", transform = "raw", selected_model = "Nug", criterion = "SSE",
      nmax = 15L, fit_max = 100L, bins = 8L, cutoff_fraction = 1, run_cv = FALSE,
      nfold = 3L, cv_max = 40L, fold_type = "random", seed = 42L,
      resolution = 12L, mask = "hull", max_distance = 1000, quick_preview = FALSE))
  job <- gsStartJob(snapshot)
  on.exit(try(gsStopJob(job), silent = TRUE), add = TRUE)
  stopifnot(is.null(job$memory_budget_mb))
  deadline <- Sys.time() + 60
  while (job$process$is_alive()) {
    if (Sys.time() > deadline) stop("Timed out waiting for threshold-removal regression.")
    Sys.sleep(.05)
  }
  stopifnot(nrow(gsCollectJob(job)$predictions) == 144L)
  gsRemoveJobFiles(job)
  stopifnot(length(ls(gsAnalysisJobs)) == 0L)
})

# A fresh UI/CSV session still loads readers only on demand.
callr::r(function(global_file, ui_file) {
  source(global_file, local = .GlobalEnv)
  source(ui_file, local = .GlobalEnv)
  unnecessary <- c("terra", "raster", "gstat", "sf", "sp", "readxl", "xml2")
  stopifnot(!any(unnecessary %in% loadedNamespaces()))
  path <- tempfile(fileext = ".csv")
  on.exit(unlink(path), add = TRUE)
  utils::write.csv(data.frame(x = 1:20, y = 2:21, value = 3:22), path, row.names = FALSE)
  stopifnot(nrow(readUploadedData(path, "small.csv")) == 20L,
    !any(unnecessary %in% loadedNamespaces()))
  invisible(TRUE)
}, args = list(global_file = normalizePath("global.R"), ui_file = normalizePath("ui.R")),
  user_profile = FALSE, system_profile = FALSE)
cat("Real worker starts without legacy RAM limits; lazy CSV/UI loading passed.\n")
