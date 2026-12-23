# Run from your app directory: Rscript check_uploads.R
# Tests upload readers independently of server.R and R/variogram.R.
source("global.R")
test_dir <- tempfile("geostats-upload-check-")
dir.create(test_dir)

expect_error <- function(expression, pattern) {
  caught <- tryCatch({ force(expression); NULL }, error = identity)
  stopifnot(inherits(caught, "error"), grepl(pattern, conditionMessage(caught)))
}

tryCatch({
  # No extension on disk, uppercase user filename, existing CSV and TXT readers.
  table_path <- file.path(test_dir, "shiny-datapath")
  writeLines(c("x,y,value", "-114,53,10", "-113,54,20", "-112,55,30"), table_path)
  csv <- readUploadedData(table_path, "observations.CSV")
  stopifnot(data.table::is.data.table(csv), nrow(csv) == 3L, csv$value[2] == 20)
  stopifnot(nrow(readUploadedData(table_path, "observations.txt")) == 3L)

  # Delimited ASCII tables remain tables.
  stopifnot(nrow(readUploadedData(table_path, "observations.ASCII")) == 3L)

  # Flat XML child fields and attributes; values become numeric.
  xml_path <- file.path(test_dir, "xml-upload")
  writeLines('<data><row><x>-114</x><y>53</y><value>10</value></row><row><x>-113</x><y>54</y><value>20</value></row></data>', xml_path)
  xml <- readUploadedData(xml_path, "observations.xml")
  stopifnot(data.table::is.data.table(xml), nrow(xml) == 2L,
            is.numeric(xml$value), xml$value[2] == 20)
  writeLines('<data><point x="-114" y="53" value="10"/><point x="-113" y="54" value="20"/></data>', xml_path)
  stopifnot(nrow(readUploadedData(xml_path, "points.XML")) == 2L)
  writeLines('<data><row><location><x>1</x></location></row></data>', xml_path)
  expect_error(readUploadedData(xml_path, "nested.xml"), "flat fields")

  # GeoJSON geometry supplies coordinates; an x property cannot replace them.
  geojson_path <- file.path(test_dir, "geojson-upload")
  writeLines('{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-114,53]},"properties":{"value":10,"x":999}},{"type":"Feature","geometry":{"type":"Point","coordinates":[-113,54]},"properties":{"value":20,"x":998}}]}', geojson_path)
  geo <- readUploadedData(geojson_path, "points.GeoJSON")
  stopifnot(data.table::is.data.table(geo), nrow(geo) == 2L,
            abs(geo$x[1] + 114) < 1e-8, abs(geo$y[1] - 53) < 1e-8,
            geo$x.1[1] == 999, identical(attr(geo, "upload_xy"), c("x", "y")))
  stopifnot(nrow(readUploadedData(geojson_path, "points.json")) == 2L)
  writeLines('{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"LineString","coordinates":[[-114,53],[-113,54]]},"properties":{"value":10}}]}', geojson_path)
  expect_error(readUploadedData(geojson_path, "lines.geojson"), "point GeoJSON")

  # Arc ASCII grid: NODATA is removed, cell-centre coordinates are preserved.
  asc_path <- file.path(test_dir, "ascii-upload")
  writeLines(c("ncols 2", "nrows 2", "xllcorner -115", "yllcorner 52",
               "cellsize 1", "NODATA_value -9999", "10 20", "30 -9999"), asc_path)
  expect_error(readUploadedData(asc_path, "grid.asc"), "no embedded CRS")
  asc <- readUploadedData(asc_path, "grid.ASC", raster_crs = "EPSG:4326")
  stopifnot(nrow(asc) == 3L, asc$band_1[1] == 10,
            abs(asc$x[1] + 114.5) < 1e-8, abs(asc$y[1] - 53.5) < 1e-8)

  # Embedded projected CRS: geographic coordinates should be near Edmonton.
  tiff_path <- file.path(test_dir, "projected.tif")
  r <- terra::rast(nrows = 2, ncols = 2, nlyrs = 2,
                   xmin = 330000, xmax = 332000, ymin = 5939000, ymax = 5941000,
                   crs = "EPSG:32612")
  terra::values(r) <- cbind(c(1, 2, NA, NA), c(4, NA, 6, NA))
  terra::writeRaster(r, tiff_path, overwrite = TRUE)
  tif <- readUploadedData(tiff_path, "projected.TIFF")
  stopifnot(nrow(tif) == 3L, all(c("x", "y", "band_1", "band_2") %in% names(tif)),
            all(tif$x > -115 & tif$x < -113), all(tif$y > 53 & tif$y < 55),
            sum(is.na(tif$band_1)) == 1L, sum(is.na(tif$band_2)) == 1L)
  expect_error(readUploadedData(table_path, "data.exe"), "Unsupported")
  cat("All upload reader checks passed.\n")
}, finally = unlink(test_dir, recursive = TRUE))
