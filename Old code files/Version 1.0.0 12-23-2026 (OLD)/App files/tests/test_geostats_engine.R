# Run from the app directory: Rscript tests/test_geostats_engine.R
source("global.R")

expect_error <- function(expression, pattern) {
  error <- tryCatch({ force(expression); NULL }, error = identity)
  stopifnot(inherits(error, "error"), grepl(pattern, conditionMessage(error)))
}

local({
  set.seed(2026)
  raw <- expand.grid(X = seq(600, 603, length.out = 12), Y = seq(750, 753, length.out = 12))
  raw[["Pb concentration (ppm)"]] <- 20 + 3 * sin(raw$X) + 2 * cos(raw$Y) + stats::rnorm(nrow(raw), 0, 0.5)
  raw$Covariate <- 0.7 * raw[[3]] + stats::rnorm(nrow(raw))
  duplicate <- raw[1, ]; duplicate[[3]] <- duplicate[[3]] + 2
  raw <- normalizeUploadColumnNames(data.table::as.data.table(rbind(raw, duplicate)))
  target <- names(raw)[3]
  prepared <- gsPrepare(raw, "X", "Y", target, 2157, scale = 1000)
  stopifnot(nrow(prepared$table) == 144L, prepared$duplicates == 1L,
    prepared$table$x[1] == 600000, prepared$table$y[1] == 750000,
    abs(prepared$table$value[1] - mean(c(raw[[target]][1], raw[[target]][145]))) < 1e-10,
    prepared$label == "Pb concentration (ppm)", all(prepared$table$replicates >= 1L),
    identical(sp::coordinates(prepared$points)[, 1], prepared$table$x))
  expect_error(gsPrepare(raw, "X", "Y", target, 4326, scale = 1000), "Kilometre")
  bad <- data.table::copy(raw); bad[[target]] <- -abs(bad[[target]])
  expect_error(gsPrepare(bad, "X", "Y", target, 2157, transform = "log1p"), "non-negative")

  cfg <- list(method = "OK", transform = "raw", selected_model = "Nug", criterion = "SSE",
    nmax = 15L, fit_max = 100L, bins = 8L, cutoff_fraction = 1, run_cv = TRUE,
    nfold = 3L, cv_max = 40L, fold_type = "random", seed = 42L,
    resolution = 12L, mask = "hull", max_distance = 1000, quick_preview = FALSE)
  result <- gsRun(prepared, cfg)
  stopifnot(nrow(result$predictions) == 144L, result$model == "Nug",
    nrow(result$cv) == 40L, all(is.finite(result$cv$prediction)),
    sum(result$comparison$Selected) == 1L,
    all(result$predictions$variance[is.finite(result$predictions$variance)] >= 0),
    gsMetrics(result$cv)$CV_coverage == 1)

  # Reproducible folds, no change to the caller's random-number state.
  before <- .Random.seed
  f1 <- gsFolds(prepared$points, 3L, "random", 9L)
  stopifnot(identical(.Random.seed, before), identical(f1, gsFolds(prepared$points, 3L, "random", 9L)))
  spatial <- gsFolds(prepared$points, 3L, "spatial", 9L)
  stopifnot(length(unique(spatial)) == 3L, all(tabulate(spatial) > 0L))

  # Audit CV calls: every prediction receives disjoint training and test sites,
  # and a newly fitted state. This also covers co-located duplicate handling.
  original_predict <- gsPredict
  original_fit <- gsFitState
  fit_calls <- 0L
  prediction_calls <- 0L
  assign("gsFitState", function(points, model, empirical, cfg) {
    fit_calls <<- fit_calls + 1L
    original_fit(points, model, empirical, cfg)
  }, envir = .GlobalEnv)
  assign("gsPredict", function(points, newdata, state, cfg) {
    prediction_calls <<- prediction_calls + 1L
    key <- function(p) paste(p$x, p$y, sep = "/")
    stopifnot(!any(key(points) %in% key(newdata)))
    original_predict(points, newdata, state, cfg)
  }, envir = .GlobalEnv)
  tryCatch({
    cv <- gsCV(prepared$points, c("Nug"), cfg)
    stopifnot(fit_calls == 3L, prediction_calls == 3L,
      length(unique(cv$results$Nug$row_id)) == 40L)
  }, finally = {
    assign("gsFitState", original_fit, envir = .GlobalEnv)
    assign("gsPredict", original_predict, envir = .GlobalEnv)
  })

  # Simple and universal kriging run with fixed, valid nugget models.
  for (method in c("SK", "UK")) {
    p <- gsPrepare(raw, "X", "Y", target, 2157, scale = 1000, method = method)
    check <- gsRun(p, cfg)
    stopifnot(any(is.finite(check$predictions$prediction)), check$cfg$method == method)
  }
  indicator <- gsPrepare(raw, "X", "Y", target, 2157, scale = 1000, method = "IK",
    threshold = stats::median(raw[[target]]))
  ik <- gsRun(indicator, cfg)
  stopifnot(all(ik$predictions$prediction[is.finite(ik$predictions$prediction)] >= 0),
    all(ik$predictions$prediction[is.finite(ik$predictions$prediction)] <= 1))
  logged <- gsPrepare(raw, "X", "Y", target, 2157, scale = 1000, transform = "log1p")
  log_result <- gsRun(logged, cfg)
  finite <- is.finite(log_result$predictions$prediction)
  stopifnot(max(abs(log_result$predictions$prediction[finite] -
    expm1(log_result$predictions$model_prediction[finite]))) < 1e-8)

  # Co-kriging learns a multivariate model inside each training fold.
  cokriging <- gsPrepare(raw, "X", "Y", target, 2157, scale = 1000, method = "CK", secondary = "Covariate")
  ck <- gsRun(cokriging, cfg)
  stopifnot(any(is.finite(ck$predictions$prediction)), !is.null(ck$fits$Nug$gstat),
    gsMetrics(ck$cv)$CV_coverage == 1)

  # Automatic selection includes a reliable baseline and reports failures;
  # it must not select a candidate with partial validation coverage.
  auto_cfg <- cfg; auto_cfg$selected_model <- "Auto"; auto_cfg$criterion <- "CV_RMSE"
  auto_cfg$quick_preview <- TRUE
  auto <- gsRun(prepared, auto_cfg)
  winner <- auto$comparison[auto$comparison$Selected, ]
  stopifnot(nrow(winner) == 1L, winner$CV_coverage == 1,
    all(names(gsModelNames) %in% auto$comparison$Model), is.null(auto$predictions))
  no_cv <- auto_cfg; no_cv$run_cv <- FALSE
  expect_error(gsRun(prepared, no_cv), "Enable cross-validation")

  # Mask preserves a full regular grid with NA outside the supported area.
  distance_cfg <- cfg; distance_cfg$mask <- "distance"; distance_cfg$max_distance <- 1; distance_cfg$resolution <- 13L
  sparse_grid <- gsGrid(prepared$points, distance_cfg)
  stopifnot(length(sparse_grid$keep) == 169L, any(sparse_grid$keep), any(!sparse_grid$keep))

  numeric_counts <- gsCountTable(c(1:100, NA_real_))
  category_counts <- gsCountTable(c("A", "A", "B", NA))
  many_categories <- gsCountTable(c(paste0("C", 1:30), "Other categories (combined)"))
  stopifnot(sum(numeric_counts$table$Count) == 100L, numeric_counts$missing == 1L,
    sum(category_counts$table$Count) == 3L, sum(many_categories$table$Count) == 31L,
    !anyDuplicated(many_categories$table$Category))
  distribution <- gsDistribution(raw[[target]], "both")
  stopifnot(nrow(distribution) == 2L * nrow(raw))
  expect_error(gsDistribution(c(-1, 2), "both"), "non-negative")
  expect_error(gsDensity(gsDistribution(rep(1, 4), "raw"), "constant"), "two distinct")

  # Build all requested ggplot objects and widget data, including saved home UI.
  plots <- list(gsHistogram(distribution, 20, "Test"), gsDensity(distribution, "Test"),
    gsCountPlot(numeric_counts, "Test"), gsVariogramPlot(result), gsPairCountPlot(result),
    gsCVObservedPlot(result), gsCVQQPlot(result), gsCVResidualPlot(result),
    gsSpatialScatter(result), gsPredictionPlot(result), gsPredictionPlot(result, TRUE))
  invisible(lapply(plots, ggplot2::ggplot_build))
  widget <- gsAddHomeButton(leaflet::leaflet() %>% leaflet::addTiles())
  stopifnot(inherits(widget, "leaflet"), length(widget$jsHooks$render) == 1L)
})
cat("Geostatistical engine and plot checks passed.\n")
