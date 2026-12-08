# From the app directory: Rscript check_column_names.R [path/to/DED_PAV.xlsx]
# These checks do not source server.R or the separate R/variogram.R module.
source("global.R")

# Exercise spaces, parentheses, operators, reserved words, a literal backtick,
# duplicate repaired names and the dot formula shorthand.
raw_names <- c("X Coordinate", "Y Coordinate", "Pb concentration (ppm)",
               "Pb.concentration..ppm.", "if", "a+b", "tick`name", ".", "X.")
raw <- data.table::as.data.table(stats::setNames(rep(list(1:4), length(raw_names)), raw_names))
safe <- normalizeUploadColumnNames(raw)
stopifnot(identical(names(safe), make.names(names(safe), unique = TRUE)),
          !anyDuplicated(names(safe)), !"." %in% names(safe),
          identical(uploadColumnLabels(safe), raw_names),
          identical(safe[[3]], 1:4))
for (column in names(safe)) {
  formula <- stats::as.formula(paste(column, "~ 1"))
  stopifnot(identical(all.vars(formula), column),
            identical(unname(stats::model.response(stats::model.frame(formula, as.data.frame(safe)))), 1:4))
}

# The formula builders already present in the app should receive safe names.
response <- names(safe)[3]
xcol <- names(safe)[1]
ycol <- names(safe)[2]
uk <- stats::as.formula(paste(response, "~", xcol, "+", ycol))
stopifnot(identical(all.vars(uk), c(response, xcol, ycol)),
          nrow(stats::model.frame(uk, as.data.frame(safe))) == 4L)
choices <- stats::setNames(names(safe), uploadColumnLabels(safe))
stopifnot(identical(unname(choices["Pb concentration (ppm)"]), response))
again <- normalizeUploadColumnNames(data.table::copy(safe))
stopifnot(identical(names(again), names(safe)),
          identical(uploadColumnLabels(again), raw_names))

# A spatial import retains its generated coordinate selection metadata.
points <- data.table::data.table(x = 1:3, y = 4:6, value = 7:9)
attr(points, "upload_xy") <- c("x", "y")
points <- normalizeUploadColumnNames(points)
stopifnot(identical(attr(points, "upload_xy"), c("x", "y")))

# CSV regression case with the exact measurement header in the supplied file.
path <- tempfile(fileext = ".csv")
tryCatch({
  writeLines(c('X,Y,"Pb concentration (ppm)"', '623.09013,816.96188,25',
               '623.09501,816.83162,35', '623.39869,816.82429,30'), path)
  data <- readUploadedData(path, "test.csv")
  stopifnot(identical(uploadColumnLabels(data), c("X", "Y", "Pb concentration (ppm)")))
  formula <- stats::as.formula(paste(names(data)[3], "~ 1"))
  stopifnot(identical(as.numeric(stats::model.response(stats::model.frame(formula, as.data.frame(data)))),
                      c(25, 35, 30)))
}, finally = unlink(path))

# Optional regression check on the actual workbook, without changing its bytes.
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) {
  workbook <- readUploadedData(args[1], basename(args[1]))
  expected <- c("X", "Y", "Pb concentration (ppm)")
  stopifnot(nrow(workbook) == 7497L, identical(uploadColumnLabels(workbook), expected),
            workbook[[3]][1] == 25)
  formula <- stats::as.formula(paste(names(workbook)[3], "~ 1"))
  stopifnot(nrow(stats::model.frame(formula, as.data.frame(workbook))) == 7497L)
  cat("Uploaded workbook formula check passed.\n")
}
cat("All column-name checks passed.\n")
