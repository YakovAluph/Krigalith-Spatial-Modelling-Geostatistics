# Batching must preserve predictions/variances for all retained kriging methods.
source("global.R")
local({
  set.seed(93)
  data <- expand.grid(x = seq(600, 602, length.out = 8), y = seq(750, 752, length.out = 8))
  data$value <- 20 + sin(data$x) + cos(data$y) + rnorm(nrow(data), 0, .2)
  data$secondary <- data$value * .8 + rnorm(nrow(data), 0, .3)
  data <- normalizeUploadColumnNames(data.table::as.data.table(data))
  cfg <- list(method = "OK", transform = "raw", selected_model = "Nug", criterion = "SSE",
    nmax = 15L, fit_max = 64L, bins = 8L, cutoff_fraction = 1, run_cv = FALSE,
    nfold = 3L, cv_max = 40L, fold_type = "random", seed = 42L,
    resolution = 10L, mask = "hull", max_distance = 1000, quick_preview = TRUE,
    prediction_chunk_size = 7L)
  for (method in c("OK", "SK", "UK", "IK", "CK")) {
    prepared <- gsPrepare(data, "x", "y", "value", 2157, scale = 1000, method = method,
      threshold = median(data$value), secondary = "secondary")
    cfg$method <- method
    result <- gsRun(prepared, cfg)
    grid <- gsGrid(prepared$points, cfg)
    targets <- grid$grid[grid$keep, ]
    original <- gsPredict(prepared$points, targets, result$fits[[result$model]], cfg)
    batches <- gsPredictBatches(prepared$points, targets, result$fits[[result$model]], cfg)
    stopifnot(isTRUE(all.equal(original, batches, tolerance = 1e-10)))
    if (method != "CK") for (family in c("Sph", "Exp", "Gau", "Mat", "Ste")) {
      state <- list(model = gstat::vgm(psill = .8, model = family, range = 500,
        nugget = .1, kappa = 1.5), code = family, warnings = character())
      original <- gsPredict(prepared$points, targets, state, cfg)
      batches <- gsPredictBatches(prepared$points, targets, state, cfg)
      stopifnot(isTRUE(all.equal(original, batches, tolerance = 1e-10)))
    }
  }
})
cat("Prediction batches match direct predictions and variances for OK/SK/UK/IK/CK.\n")
