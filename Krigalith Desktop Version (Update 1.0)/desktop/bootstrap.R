main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 3L) stop("Krigalith must be started from its desktop launcher.")
  app_dir <- normalizePath(args[1], winslash = "/", mustWork = TRUE)
  session_dir <- normalizePath(args[2], winslash = "/", mustWork = TRUE)
  port <- as.integer(args[3])
  if (!is.finite(port) || port < 1L || port > 65535L) stop("Invalid local port.")
  setwd(app_dir)
  options(shiny.launch.browser = FALSE, shiny.autoreload = FALSE)
  shutdown_file <- file.path(session_dir, "shutdown.request")
  check_shutdown <- function() {
    if (file.exists(shutdown_file)) shiny::stopApp()
    else later::later(check_shutdown, .4)
  }
  later::later(check_shutdown, .4)
  shiny::runApp(appDir = app_dir, host = "127.0.0.1", port = port,
    launch.browser = FALSE, quiet = FALSE)
}
main()
