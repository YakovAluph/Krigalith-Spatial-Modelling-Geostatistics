# Display-only appearance. Calculation settings, numeric values and continuous
# scientific palettes are not changed. Saved histogram exports keep a light theme.
gsDisplayPlot <- function(plot, night = FALSE) {
  if (!isTRUE(night)) return(plot)
  plot$layers <- lapply(plot$layers, function(layer) {
    copy <- ggplot2::ggproto(NULL, layer)
    params <- copy$aes_params
    if (identical(params$colour, "#18536f")) params$colour <- "#93cfe3"
    if (identical(params$colour, "#b43030")) params$colour <- "#ff969b"
    if (identical(params$colour, "white")) params$colour <- "#182632"
    if (identical(params$fill, "#18536f")) params$fill <- "#579fb9"
    copy$aes_params <- params
    copy
  })
  plot + ggplot2::theme(
    text = ggplot2::element_text(colour = "#dce7ef"),
    plot.title = ggplot2::element_text(colour = "#edf4f9", face = "bold"),
    plot.subtitle = ggplot2::element_text(colour = "#b7cbdc"),
    plot.caption = ggplot2::element_text(colour = "#b7cbdc"),
    axis.title = ggplot2::element_text(colour = "#dce7ef"),
    axis.text = ggplot2::element_text(colour = "#c1d2e0"),
    legend.title = ggplot2::element_text(colour = "#e2edf5"),
    legend.text = ggplot2::element_text(colour = "#c8d9e6"),
    strip.text = ggplot2::element_text(colour = "#e2edf5"),
    strip.background = ggplot2::element_rect(fill = "#263d50", colour = NA),
    plot.background = ggplot2::element_rect(fill = "#182632", colour = NA),
    panel.background = ggplot2::element_rect(fill = "#182632", colour = NA),
    legend.background = ggplot2::element_rect(fill = "#182632", colour = NA),
    legend.box.background = ggplot2::element_rect(fill = "#182632", colour = NA),
    legend.key = ggplot2::element_rect(fill = "#182632", colour = NA),
    panel.grid.major = ggplot2::element_line(colour = "#354b5e"),
    panel.grid.minor = ggplot2::element_blank()
  )
}
