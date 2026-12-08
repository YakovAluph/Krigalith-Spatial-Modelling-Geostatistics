# Run from the app directory: Rscript tests/test_analysis_jobs.R
# Uses real child R processes, a real gstat result, and a compiled BLAS workload.
source("global.R")
local({
  old_options <- options(krigalith.maxConcurrentAnalyses = 1L)
  on.exit(options(old_options), add = TRUE)
  if (!requireNamespace("callr", quietly = TRUE)) stop("Install callr before running these checks.")
  jobs <- list()
  on.exit(for (job in jobs) try(gsStopJob(job), silent = TRUE), add = TRUE)
  set.seed(2026)
  raw <- expand.grid(X = seq(600, 603, length.out = 12), Y = seq(750, 753, length.out = 12))
  raw[["Pb concentration (ppm)"]] <- 20 + 3 * sin(raw$X) + 2 * cos(raw$Y) + rnorm(nrow(raw), 0, 0.5)
  raw <- normalizeUploadColumnNames(data.table::as.data.table(raw))
  cfg <- list(method = "OK", transform = "raw", selected_model = "Nug", criterion = "SSE",
    nmax = 15L, fit_max = 100L, bins = 8L, cutoff_fraction = 1, run_cv = FALSE,
    nfold = 3L, cv_max = 40L, fold_type = "random", seed = 42L,
    resolution = 12L, mask = "hull", max_distance = 1000, quick_preview = FALSE)
  snapshot <- list(data = raw, cfg = cfg, prepare = list(xcol = "X", ycol = "Y", valcol = names(raw)[3],
    crs_wkt = sf::st_crs(2157)$wkt, scale = 1000, threshold = 0, secondary = NULL))
  wait_until <- function(predicate, timeout = 60) {
    deadline <- Sys.time() + timeout
    while (!isTRUE(predicate())) {
      if (Sys.time() > deadline) stop("Timed out waiting for the worker.")
      Sys.sleep(0.05)
    }
  }
  real_job <- gsStartJob(snapshot)
  jobs[[length(jobs) + 1L]] <- real_job
  busy <- tryCatch(gsStartJob(snapshot), error = identity)
  stopifnot(inherits(busy, "error"), grepl("Another analysis is running", conditionMessage(busy)))
  wait_until(function() !real_job$process$is_alive())
  result <- gsCollectJob(real_job)
  outcome <- readRDS(file.path(real_job$directory, "outcome.rds"))
  stopifnot(!any(c("shiny", "shinythemes", "shinyjs", "DT", "leaflet", "raster", "terra", "ggplot2", "dplyr") %in% outcome$worker_namespaces))
  reference <- gsRun(gsPrepare(raw, "X", "Y", names(raw)[3], 2157, scale = 1000), cfg)
  stopifnot(isTRUE(all.equal(result$predictions, reference$predictions)),
    result$model == "Nug", nrow(result$predictions) == 144L,
    result$prepared$label == "Pb concentration (ppm)")
  gsRemoveJobFiles(real_job)
  stopifnot(!dir.exists(real_job$directory))
  stopifnot(length(ls(gsAnalysisJobs)) == 0L)
  options(krigalith.maxConcurrentAnalyses = 2L)

  # Stop during compiled native work, while another session's worker continues.
  fixture <- tempfile("krigalith-test-worker-", fileext = ".R")
  on.exit(unlink(fixture), add = TRUE)
  writeLines(c(paste0("source(", encodeString(normalizePath("global.R"), quote = '"'), ")"),
    "gsRun <- function(prepared, cfg, progress) {",
    "  progress('Testing cancellable native computation')",
    "  block <- matrix(1, 1800L, 1800L)",
    "  repeat { answer <- crossprod(block) }",
    "}"), fixture)
  busy_job <- gsStartJob(snapshot, global_file = fixture)
  jobs[[length(jobs) + 1L]] <- busy_job
  other_job <- gsStartJob(snapshot)
  jobs[[length(jobs) + 1L]] <- other_job
  stopifnot(busy_job$id != other_job$id)
  wait_until(function() identical(gsReadJobProgress(busy_job)$detail, "Testing cancellable native computation"))
  elapsed <- system.time(gsStopJob(busy_job))[["elapsed"]]
  stopifnot(!busy_job$process$is_alive(), !dir.exists(busy_job$directory), elapsed < 5)
  wait_until(function() !other_job$process$is_alive())
  stopifnot(nrow(gsCollectJob(other_job)$predictions) == 144L)
  gsRemoveJobFiles(other_job)

  # A worker-side validation error is recoverable and its temporary data is deleted.
  invalid <- snapshot
  invalid$prepare$valcol <- "does_not_exist"
  failed_job <- gsStartJob(invalid)
  jobs[[length(jobs) + 1L]] <- failed_job
  wait_until(function() !failed_job$process$is_alive())
  error <- tryCatch(gsCollectJob(failed_job), error = identity)
  stopifnot(inherits(error, "error"), grepl("Choose distinct", conditionMessage(error)))
  gsStopJob(failed_job)
  stopifnot(!dir.exists(failed_job$directory))
  cat(sprintf("Background result parity, native-work cancellation (%.3fs), session isolation and failure cleanup passed.\n", elapsed))
})
