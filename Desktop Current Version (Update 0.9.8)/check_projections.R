# From the app directory: Rscript check_projections.R
# Requires packages installed for global.R; does not load R/variogram.R.
source("global.R")

expect_error <- function(expression, pattern) {
  caught <- tryCatch({ force(expression); NULL }, error = identity)
  stopifnot(inherits(caught, "error"), grepl(pattern, conditionMessage(caught)))
}

# All 60 zones in both hemispheres. Check both EPSG mapping and geometry:
# 500000m easting on each central meridian at the equator is independent
# of the selected zone; the Southern false northing is 10000000m.
for (zone in 1:60) {
  for (hemisphere in c("N", "S")) {
    crs <- resolveProjectionCRS("utm", "WGS84", as.character(zone), hemisphere)
    expected_epsg <- if (hemisphere == "N") 32600L + zone else 32700L + zone
    stopifnot(crs$epsg == expected_epsg)
    point <- sf::st_as_sf(
      data.frame(x = 500000, y = if (hemisphere == "N") 0 else 10000000),
      coords = c("x", "y"), crs = crs)
    xy <- sf::st_coordinates(sf::st_transform(point, 4326))
    stopifnot(abs(xy[1, 1] - (6 * zone - 183)) < 1e-6,
              abs(xy[1, 2]) < 1e-6)
  }
}

for (zone in 1:23) {
  stopifnot(resolveProjectionCRS("utm", "NAD83", as.character(zone), "N")$epsg == 26900L + zone)
}
for (zone in 28:38) {
  stopifnot(resolveProjectionCRS("utm", "ETRS89", as.character(zone), "N")$epsg == 25800L + zone)
}

# Irish Transverse Mercator's false origin is 600000 E, 750000 N at
# longitude -8, latitude 53.5. Distinguish this from TM75 / Irish Grid.
itm <- resolveProjectionCRS("2157")
point <- sf::st_as_sf(data.frame(x = 600000, y = 750000), coords = c("x", "y"), crs = itm)
xy <- sf::st_coordinates(sf::st_transform(point, 4326))
stopifnot(abs(xy[1, 1] + 8) < 0.005, abs(xy[1, 2] - 53.5) < 0.005)
for (epsg in c("2157", "29903", "27700", "2154", "2193", "3347")) {
  crs <- resolveProjectionCRS(epsg)
  stopifnot(crs$epsg == as.integer(epsg), !isTRUE(crs$IsGeographic))
}
stopifnot(resolveProjectionCRS("custom", custom_epsg = "EPSG:2157")$epsg == 2157L,
          resolveProjectionCRS("custom", custom_epsg = " 32612 ")$epsg == 32612L,
          resolveProjectionCRS("longlat", allow_geographic = TRUE)$epsg == 4326L)

expect_error(resolveProjectionCRS(""), "Choose the source projection")
expect_error(resolveProjectionCRS("utm", "", "12", "N"), "datum")
expect_error(resolveProjectionCRS("utm", "WGS84", "", "N"), "zone")
expect_error(resolveProjectionCRS("utm", "WGS84", "61", "N"), "zone")
expect_error(resolveProjectionCRS("utm", "WGS84", "12.5", "N"), "zone")
expect_error(resolveProjectionCRS("utm", "WGS84", "12", ""), "hemisphere")
expect_error(resolveProjectionCRS("utm", "WGS84", "12", "U"), "hemisphere")
expect_error(resolveProjectionCRS("utm", "NAD83", "12", "S"), "Northern")
expect_error(resolveProjectionCRS("utm", "NAD83", "24", "N"), "zones 1-23")
expect_error(resolveProjectionCRS("utm", "ETRS89", "12", "N"), "zones 28-38")
expect_error(resolveProjectionCRS("custom", custom_epsg = ""), "Enter the source")
expect_error(resolveProjectionCRS("custom", custom_epsg = "EPSG:no"), "EPSG number")
expect_error(resolveProjectionCRS("custom", custom_epsg = "99999999"), "not recognised")
expect_error(resolveProjectionCRS("custom", custom_epsg = "4326"), "projected EPSG")
expect_error(resolveProjectionCRS("custom", custom_epsg = "4978"), "projected EPSG")

# Namespaces let table and raster selectors coexist with no duplicate IDs.
table_ui <- as.character(projectionControls("source"))
raster_ui <- as.character(projectionControls("raster", allow_geographic = TRUE))
stopifnot(grepl('id="sourceUtmZone"', table_ui, fixed = TRUE),
          grepl('value="60"', table_ui, fixed = TRUE),
          grepl('id="rasterUtmZone"', raster_ui, fixed = TRUE),
          grepl('value="longlat"', raster_ui, fixed = TRUE))
stopifnot(projectionCRSFromInputs(list(sourceProjection = "2157"), "source")$epsg == 2157L)

# WKT is retained on the source Spatial object, prediction grid and raster.
coordinates <- data.frame(x = c(600000, 600100, 600000, 600100),
                          y = c(750000, 750000, 750100, 750100), value = 1:4)
spatial <- methods::as(sf::st_as_sf(coordinates, coords = c("x", "y"), crs = itm), "Spatial")
grid <- sp::SpatialPoints(coordinates[, c("x", "y")])
sp::proj4string(grid) <- spatial@proj4string
r <- raster::rasterFromXYZ(coordinates)
raster::crs(r) <- spatial@proj4string
stopifnot(sf::st_crs(grid@proj4string)$epsg == 2157L,
          sf::st_crs(raster::crs(r))$epsg == 2157L)

# A missing raster CRS resolves the dropdowns lazily; an embedded CRS ignores
# those controls. This avoids requiring unrelated choices for a valid GeoTIFF.
test_dir <- tempfile("projection-raster-check-")
dir.create(test_dir)
tryCatch({
  asc_path <- file.path(test_dir, "missing-crs.asc")
  writeLines(c("ncols 2", "nrows 2", "xllcorner 600000", "yllcorner 750000",
               "cellsize 100", "NODATA_value -9999", "1 2", "3 4"), asc_path)
  imported <- readUploadedData(asc_path, "itm.asc",
    raster_crs = function() projectionCRSFromInputs(list(rasterProjection = "2157"), "raster")$wkt)
  stopifnot(nrow(imported) == 4L, all(imported$x > -9 & imported$x < -7),
            all(imported$y > 53 & imported$y < 54))
  tif_path <- file.path(test_dir, "embedded.tif")
  terra::writeRaster(terra::rast(r), tif_path, overwrite = TRUE)
  embedded <- readUploadedData(tif_path, "embedded.tif",
    raster_crs = function() stop("This must not be called for embedded CRS"))
  stopifnot(nrow(embedded) == 4L)
}, finally = unlink(test_dir, recursive = TRUE))

cat("All projection checks passed.\n")
