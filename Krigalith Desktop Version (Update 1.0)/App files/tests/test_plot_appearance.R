# The visual theme must not change histogram statistics or mapped scientific colors.
source("global.R")
local({
  histogram <- gsHistogram(gsDistribution(1:100, "both"), 12, "Test measurement")
  original_layers <- lapply(histogram$layers, function(layer) layer$aes_params)
  light <- ggplot2::ggplot_build(histogram)
  night <- ggplot2::ggplot_build(gsDisplayPlot(histogram, TRUE))
  columns <- c("x", "y", "xmin", "xmax", "count", "density", "PANEL")
  stopifnot(isTRUE(all.equal(light$data[[1]][columns], night$data[[1]][columns])),
    identical(lapply(histogram$layers, function(layer) layer$aes_params), original_layers),
    identical(gsDisplayPlot(histogram, FALSE), histogram))

  grid <- expand.grid(x = 1:5, y = 1:5)
  grid$prediction <- seq_len(nrow(grid))
  grid$sd_model <- sqrt(grid$prediction)
  result <- list(predictions = grid, prediction_label = "Test measurement")
  for (uncertainty in c(FALSE, TRUE)) {
    plot <- gsPredictionPlot(result, uncertainty)
    before <- ggplot2::ggplot_build(plot)$data[[1]]
    after <- ggplot2::ggplot_build(gsDisplayPlot(plot, TRUE))$data[[1]]
    stopifnot(identical(before$x, after$x), identical(before$y, after$y),
      identical(before$fill, after$fill))
  }
})
cat("Display themes preserve statistics, scientific palettes and original plot objects.\n")
