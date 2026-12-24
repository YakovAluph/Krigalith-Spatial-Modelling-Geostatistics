# Bundled into global.R. No separate source() of this file is needed by the app.
# Each session owns its worker. Only paths, not user data, pass through callr's
# own argument/result files; dataset and result files live in the private job dir.
gsStartJob <- function(snapshot, global_file = "global.R") {
  if (!requireNamespace("callr", quietly = TRUE))
    stop("Install the callr package once with install.packages('callr'), then run again.", call. = FALSE)
  global_file <- normalizePath(global_file, winslash = "/", mustWork = TRUE)
  directory <- tempfile("krigalith-job-")
  if (!dir.create(directory, mode = "0700")) stop("Could not create a temporary analysis directory.")
  directory <- normalizePath(directory, winslash = "/", mustWork = TRUE)
  started <- FALSE
  on.exit(if (!started) unlink(directory, recursive = TRUE, force = TRUE), add = TRUE)
  saveRDS(snapshot, file.path(directory, "input.rds"), compress = FALSE)
  process <- callr::r_bg(
    function(global_file, directory) {
      source(global_file, local = .GlobalEnv)
      gsJobWorker(directory)
      invisible(NULL)
    },
    args = list(global_file = global_file, directory = directory),
    libpath = .libPaths(), user_profile = FALSE, system_profile = FALSE,
    stdout = file.path(directory, "worker.stdout"),
    stderr = file.path(directory, "worker.stderr"),
    env = c(callr::rcmd_safe_env(), TMPDIR = directory, TMP = directory, TEMP = directory),
    supervise = TRUE, cleanup = TRUE, cleanup_tree = TRUE
  )
  started <- TRUE
  list(id = basename(directory), directory = directory, process = process)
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
    prepared <- if (!is.null(cfg$volume)) v3Prepare(snapshot$data,args,cfg) else gsPrepare(snapshot$data, args$xcol, args$ycol, args$valcol,
      sf::st_crs(args$crs_wkt), scale = args$scale, transform = cfg$transform,
      method = cfg$method, threshold = args$threshold, secondary = args$secondary)
    result <- gsRun(prepared, cfg, report)
    report("Preparing the completed results", 0.98)
    saveRDS(result, file.path(directory, "result.rds"), compress = FALSE)
    list(ok = TRUE)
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
  readRDS(file.path(job$directory, "result.rds"))
}

gsRemoveJobFiles <- function(job) {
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
