# Bundled into global.R. No separate source() of this file is needed by the app.
# Each session owns its worker. Only paths, not user data, pass through callr's
# own argument/result files; dataset and result files live in the private job dir.
gsAnalysisJobs <- new.env(parent = emptyenv())

# This edition has no app-enforced RAM admission or automatic memory stop.
# Hosting limits still apply; Stop remains available to the user.

gsStartJob <- function(snapshot, global_file = "global.R") {
  if (!requireNamespace("callr", quietly = TRUE))
    stop("Install the callr package once with install.packages('callr'), then run again.", call. = FALSE)
  global_file <- normalizePath(global_file, winslash = "/", mustWork = TRUE)
  # This gate is shared by sessions in the same Shiny process. Completed jobs
  # keep their files until their owner collects them; only their slot is freed.
  for (id in ls(gsAnalysisJobs, all.names = TRUE))
    if (!gsAnalysisJobs[[id]]$process$is_alive()) rm(list = id, envir = gsAnalysisJobs)
  maximum <- as.integer(getOption("krigalith.maxConcurrentAnalyses", 1L))
  if (length(maximum) != 1L || is.na(maximum) || maximum < 1L)
    stop("krigalith.maxConcurrentAnalyses must be a positive integer.")
  if (length(ls(gsAnalysisJobs, all.names = TRUE)) >= maximum)
    stop("Another analysis is running. Please wait for it to finish, then press Run Analysis again.", call. = FALSE)
  # Reclaim unreachable objects from earlier runs before starting a worker.
  invisible(gc(full = TRUE))
  directory <- tempfile("krigalith-job-")
  if (!dir.create(directory, mode = "0700")) stop("Could not create a temporary analysis directory.")
  directory <- normalizePath(directory, winslash = "/", mustWork = TRUE)
  started <- FALSE
  on.exit(if (!started) unlink(directory, recursive = TRUE, force = TRUE), add = TRUE)
  saveRDS(snapshot, file.path(directory, "input.rds"), compress = FALSE)
  worker_env <- callr::rcmd_safe_env()
  worker_env[c("KRIGALITH_COMPUTE_WORKER", "OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS",
    "MKL_NUM_THREADS", "VECLIB_MAXIMUM_THREADS", "TMPDIR", "TMP", "TEMP")] <-
    c("1", "1", "1", "1", "1", directory, directory, directory)
  process <- callr::r_bg(
    function(global_file, directory) {
      source(global_file, local = .GlobalEnv)
      # Register the spatial classes and methods without attaching UI packages.
      loadNamespace("sf")
      loadNamespace("sp")
      loadNamespace("gstat")
      data.table::setDTthreads(1L)
      gsJobWorker(directory)
      invisible(NULL)
    },
    args = list(global_file = global_file, directory = directory),
    libpath = .libPaths(), user_profile = FALSE, system_profile = FALSE,
    stdout = file.path(directory, "worker.stdout"),
    stderr = file.path(directory, "worker.stderr"),
    env = worker_env,
    supervise = TRUE, cleanup = TRUE, cleanup_tree = TRUE
  )
  started <- TRUE
  job <- list(id = basename(directory), directory = directory, process = process)
  gsAnalysisJobs[[job$id]] <- job
  job
}

gsJobWorker <- function(directory) {
  # Progress files have unique names and are renamed only after a complete write.
  # This avoids partially read RDS files, including on Windows.
  sequence <- 0L
  fraction <- 0
  cfg <- NULL
  report <- function(detail, value = NULL) {
    sequence <<- sequence + 1L
    if (is.null(value)) {
      folds <- if (is.null(cfg)) 5 else cfg$nfold
      value <- min(0.8, 0.08 + 0.72 * sequence / (10 + 6 * folds))
      if (startsWith(detail, "Building the prediction grid")) value <- 0.82
      if (startsWith(detail, "Predicting with the selected model")) value <- 0.88
      cells <- regmatches(detail, regexec("^Predicting grid cells: ([0-9]+) / ([0-9]+)$", detail))[[1]]
      if (length(cells) == 3L) value <- 0.88 + 0.10 * as.numeric(cells[2]) / as.numeric(cells[3])
    }
    fraction <<- max(fraction, min(1, value))
    temporary <- tempfile(".progress-", tmpdir = directory)
    saveRDS(list(value = fraction, detail = detail), temporary, compress = FALSE)
    destination <- file.path(directory, sprintf("progress-%06d.rds", sequence))
    if (!file.rename(temporary, destination)) {
      unlink(temporary)
      stop("Could not publish analysis progress.")
    }
    invisible(NULL)
  }
  outcome <- tryCatch({
    report("Preparing the uploaded data", 0.03)
    snapshot <- readRDS(file.path(directory, "input.rds"))
    cfg <- snapshot$cfg
    args <- snapshot$prepare
    prepared <- gsPrepare(snapshot$data, args$xcol, args$ycol, args$valcol,
      sf::st_crs(args$crs_wkt), scale = args$scale, transform = cfg$transform,
      method = cfg$method, threshold = args$threshold, secondary = args$secondary)
    # The raw uploaded table may be much wider than the selected model fields.
    # It is already retained by the parent; do not retain a second worker copy.
    rm(snapshot)
    invisible(gc(FALSE))
    result <- gsRun(prepared, cfg, report)
    report("Preparing the completed results", 0.98)
    saveRDS(result, file.path(directory, "result.rds"), compress = FALSE)
    list(ok = TRUE, worker_namespaces = loadedNamespaces())
  }, error = function(e) list(ok = FALSE, message = conditionMessage(e)))
  saveRDS(outcome, file.path(directory, "outcome.rds"), compress = FALSE)
  invisible(NULL)
}

gsReadJobProgress <- function(job) {
  files <- list.files(job$directory, pattern = "^progress-[0-9]{6}\\.rds$", full.names = TRUE)
  if (!length(files)) return(list(value = 0.01, detail = "Starting analysis"))
  # A cancelled worker may disappear between listing and reading.
  tryCatch(readRDS(tail(sort(files), 1L)), error = function(e) NULL)
}

gsCollectJob <- function(job) {
  if (job$process$is_alive()) stop("The analysis is still running.")
  job$process$get_result()  # Surfaces worker startup errors or an unexpected exit.
  outcome <- readRDS(file.path(job$directory, "outcome.rds"))
  if (!isTRUE(outcome$ok)) stop(outcome$message, call. = FALSE)
  loadNamespace("sp") # Register result classes without loading the fitting/UI stack.
  readRDS(file.path(job$directory, "result.rds"))
}

gsRemoveJobFiles <- function(job) {
  if (exists(job$id, envir = gsAnalysisJobs, inherits = FALSE))
    rm(list = job$id, envir = gsAnalysisJobs)
  if (dir.exists(job$directory)) {
    status <- unlink(job$directory, recursive = TRUE, force = TRUE)
    if (status != 0L) warning("Some temporary analysis files could not be removed.")
  }
  invisible(NULL)
}

gsStopJob <- function(job) {
  # kill_tree stops compiled kriging calls too; it does not depend on the next
  # R-level progress update. The main Shiny process and upload remain intact.
  if (job$process$is_alive()) {
    try(job$process$kill_tree(), silent = TRUE)
    if (job$process$is_alive()) try(job$process$kill(), silent = TRUE)
    job$process$wait(timeout = 1000)
  }
  if (job$process$is_alive()) stop("The analysis worker could not be stopped. Please press Stop again.")
  gsRemoveJobFiles(job)
  invisible(NULL)
}

# Bound native prediction allocations and preserve the original grid row order.
gsPredictBatches <- function(points, newdata, state, cfg, progress = function(...) NULL) {
  total <- nrow(newdata)
  size <- if (is.null(cfg$prediction_chunk_size)) 2000L else as.integer(cfg$prediction_chunk_size)
  if (length(size) != 1L || is.na(size) || size < 1L) stop("Prediction chunk size must be positive.")
  if (total < 1L) stop("The prediction area has no cells.")
  answer <- data.frame(model_prediction = rep(NA_real_, total), variance = rep(NA_real_, total))
  for (first in seq.int(1L, total, by = size)) {
    indices <- seq.int(first, min(first + size - 1L, total))
    block <- gsPredict(points, newdata[indices, ], state, cfg)
    answer$model_prediction[indices] <- block$model_prediction
    answer$variance[indices] <- block$variance
    progress(sprintf("Predicting grid cells: %d / %d", tail(indices, 1L), total))
  }
  answer
}
