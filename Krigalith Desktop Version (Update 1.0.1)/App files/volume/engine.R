# Full edition. Coordinates passed to gstat are Euclidean (east, north, up).
# The geographic CRS is never attached to a scaled 3D coordinate matrix.
v3Spatial <- function(tab, centre, factor) {
  xyz <- cbind(E = tab$x - centre[1], N = tab$y - centre[2], U = (tab$up - centre[3]) * factor)
  tab$tx <- xyz[,1]
  tab$ty <- xyz[,2]
  tab$tz <- xyz[,3]
  sp::SpatialPointsDataFrame(xyz, as.data.frame(tab), match.ID = FALSE)
}

v3Transform <- function(xy, from, to) {
  xy <- as.matrix(xy)
  if (isTRUE(sf::st_crs(from) == sf::st_crs(to))) return(xy)
  out <- sf::sf_project(sf::st_crs(from)$wkt, sf::st_crs(to)$wkt, xy,
                        keep = TRUE, authority_compliant = FALSE)
  if (nrow(out) != nrow(xy) || any(!is.finite(out))) stop("Coordinate conversion failed. Check the CRS and units.")
  out
}

v3Raster <- function(file, xy, crs) {
  if (is.null(file) || !tolower(tools::file_ext(file$name)) %in% c("tif","tiff"))
    stop("Choose a ground GeoTIFF with an embedded horizontal CRS.")
  path <- tempfile(fileext = ".tif")
  on.exit(unlink(path), add = TRUE)
  if (!file.copy(file$datapath, path)) stop("Cannot read the ground GeoTIFF. Select it again.")
  dem <- gsRasterFile(path)
  if (!nzchar(terra::crs(dem))) stop("The ground GeoTIFF needs an embedded CRS.")
  pos <- v3Transform(xy, crs, terra::crs(dem))
  heights <- terra::extract(dem[[1]], pos, method = "bilinear")[[1L]]
  if (length(heights) != nrow(xy)) stop("Cannot read ground heights from the first band.")
  heights
}

v3Prepare <- function(data, args, cfg) {
  opt <- cfg$volume
  terrain <- opt$terrain
  if (!terrain %in% c("flat","survey","dem","local","sea")) stop("Choose a ground reference.")
  if (!opt$reference %in% c("height","depth","msl")) stop("Choose the meaning of Z.")
  if (terrain == "sea" && (opt$reference != "msl" || !opt$target %in% c("auto","msl")))
    stop("Sea level alone needs sea-level Z and either Full sampled range or Custom sea-level elevations. For ground-relative output supply terrain.")
  if (terrain == "local" && (opt$reference == "msl" || opt$target == "msl"))
    stop("Sea-level coordinates require a survey column, GeoTIFF or known constant ground elevation.")
  if (length(opt$zfactor)!=1L || !is.finite(opt$zfactor) || opt$zfactor <= 0 || opt$zfactor > 1000)
    stop("Use a vertical distance multiplier above 0 and at most 1000.")
  if (!opt$units %in% c("m","ft")) stop("Choose metres or international feet.")
  cols <- c(args$xcol, args$ycol, args$valcol, opt$zcol,
    if (terrain == "survey") opt$groundcol, if (cfg$method == "CK") args$secondary)
  if (length(cols) != 4L + (terrain == "survey") + (cfg$method == "CK") ||
      any(!nzchar(cols)) || anyDuplicated(cols) || !all(cols %in% names(data)))
    stop("Choose distinct X, Y, Z and measurement columns, plus separate ground and secondary fields when needed.")
  crs <- sf::st_crs(args$crs_wkt)
  metre <- tolower(crs$units_gdal) %in% c("m","metre","meter","metres","meters")
  if (is.na(crs) || !args$scale %in% c(1,1000) || (args$scale == 1000 && !metre))
    stop("Check the horizontal CRS and coordinate units.")
  if (identical(attr(data,"upload_xy"),c(args$xcol,args$ycol)) && !isTRUE(crs == sf::st_crs(4326)))
    stop("Use WGS84 for generated longitude and latitude.")
  num <- function(col) suppressWarnings(as.numeric(as.character(data[[col]])))
  raw <- data.frame(x = num(args$xcol)*args$scale, y = num(args$ycol)*args$scale,
                    z = num(opt$zcol) * if (opt$units == "ft") 0.3048 else 1,
                    value = num(args$valcol))
  if (cfg$method == "CK") raw$secondary <- num(args$secondary)
  if (terrain == "survey") raw$ground <- num(opt$groundcol)
  good <- Reduce('&', lapply(raw, is.finite))
  raw <- raw[good,,drop=FALSE]
  if (nrow(raw) < 10L) stop("At least 10 complete numeric XYZ samples are required.")
  if (isTRUE(crs$IsGeographic) && any(abs(raw$x)>180 | abs(raw$y)>90))
    stop("Longitude or latitude outside valid bounds. Check the source projection.")
  if (opt$reference == "depth" && any(raw$z < 0))
    stop("Depth is positive down. For negative underground Z choose signed height instead.")
  xy <- as.matrix(raw[,c("x","y")])
  ll <- v3Transform(xy, crs, 4326)
  if (any(abs(ll[,1]) > 180 | abs(ll[,2]) > 90) || diff(range(ll[,1])) > 180)
    stop("Check the projection. Use one local study area that does not cross the date line.")
  work <- crs
  if (isTRUE(crs$IsGeographic) || !metre) {
    work <- sf::st_crs(sprintf("+proj=aeqd +lat_0=%.10f +lon_0=%.10f +datum=WGS84 +units=m +no_defs",
                               mean(ll[,2]), mean(ll[,1])))
    xy <- v3Transform(xy, crs, work)
  }
  if (diff(range(xy[,1])) < 1e-6 || diff(range(xy[,2])) < 1e-6)
    stop("The study area needs both east-west and north-south extent.")
  if (terrain %in% c("local","sea")) raw$ground <- 0
  if (terrain == "flat") {
    if (length(opt$ground) != 1L || !is.finite(opt$ground)) stop("Enter the known ground elevation in metres above sea level.")
    raw$ground <- opt$ground
  }
  if (terrain == "dem") raw$ground <- v3Raster(opt$file, xy, work)
  if (any(!is.finite(raw$ground))) stop("The ground raster must cover all sample locations without missing elevations.")
  raw$x <- xy[,1]
  raw$y <- xy[,2]
  raw$up <- switch(opt$reference, height = raw$ground + raw$z, depth = raw$ground - raw$z, msl = raw$z)
  raw <- data.table::as.data.table(raw)
  sites <- raw[, list(ground = mean(ground), span = diff(range(ground))), by = c("x","y")]
  if (any(sites$span > 1e-6)) stop("Ground elevations disagree at one or more repeated X/Y locations.")
  if (nrow(sites)<3L || qr(scale(as.matrix(sites[,list(x,y)])))$rank < 2L)
    stop("3D needs a non-collinear horizontal survey area.")
  tab <- raw[, list(value = mean(value), ground = mean(ground), replicates = .N,
                    secondary = if (cfg$method == "CK") mean(secondary) else NA_real_),
             by = c("x","y","up")]
  if (cfg$method != "CK") tab$secondary <- NULL
  if (nrow(tab) < 10L || diff(range(tab$up)) < 1e-6 ||
      qr(scale(as.matrix(tab[,list(x,y,up)])))$rank < 3L)
    stop("3D requires at least 10 distinct XYZ locations spanning a volume. For a single flat layer choose 2D.")
  if (cfg$method == "IK") {
    if (cfg$transform != "raw" || !is.finite(args$threshold) ||
        args$threshold <= min(tab$value) || args$threshold >= max(tab$value))
      stop("Indicator kriging needs raw values and a threshold inside their range.")
    tab$model_value <- as.numeric(tab$value > args$threshold)
  } else {
    if (cfg$transform == "log1p" && any(tab$value < 0)) stop("Log mode needs non-negative measurements.")
    tab$model_value <- if (cfg$transform == "log1p") log1p(tab$value) else tab$value
  }
  if (!is.finite(var(tab$model_value)) || var(tab$model_value) <= 0) stop("The measurement needs variation.")
  tab$height_m <- if (terrain=="sea") NA_real_ else tab$up - tab$ground
  centre <- c(mean(tab$x),mean(tab$y),mean(tab$up))
  tab <- as.data.frame(tab)
  list(points = v3Spatial(tab, centre, opt$zfactor), table = tab, crs = work, input_crs = crs,
       centre = centre, sites = as.data.frame(sites), label = uploadColumnLabels(data)[match(args$valcol,names(data))],
       method = cfg$method, transform = cfg$transform, threshold = args$threshold,
       dropped = sum(!good), duplicates = nrow(raw)-nrow(tab),
       distance_units = sprintf("3D metres (vertical x %g)", opt$zfactor))
}

v3Ground <- function(prep, xy, opt) {
  sites <- prep$sites
  if (opt$terrain == "dem") return(v3Raster(opt$file, xy, prep$crs))
  if (opt$terrain != "survey") return(rep(sites$ground[1],nrow(xy)))
  # At surveyed locations honour the observation exactly. Otherwise, local IDW^2.
  near <- FNN::get.knnx(as.matrix(sites[,c("x","y")]), xy, k=min(8L,nrow(sites)))
  values <- matrix(sites$ground[near$nn.index], nrow=nrow(xy))
  weights <- 1/pmax(near$nn.dist,1e-8)^2
  h <- rowSums(weights*values)/rowSums(weights)
  exact <- near$nn.dist[,1] < 1e-7
  h[exact] <- values[exact,1]
  h
}

v3Levels <- function(tab, opt) {
  mode <- opt$target
  if (!mode %in% c("auto","below","surface","above","relative","msl")) stop("Choose an output volume.")
  if (mode == "surface") return(0)
  if (length(opt$layers)!=1L || !is.finite(opt$layers) || opt$layers < 2 || opt$layers > 41 ||
      opt$layers != floor(opt$layers)) stop("Choose 2 to 41 whole vertical levels.")
  lim <- switch(mode, auto = range(if (opt$reference=="msl") tab$up else tab$height_m),
    below = c(-opt$extent,0), above = c(0,opt$extent), c(opt$low,opt$high))
  if (length(lim)!=2L || any(!is.finite(lim)) || lim[1] >= lim[2])
    stop("The upper level must exceed the lower level. For a single surface choose Ground surface.")
  seq(lim[1],lim[2],length.out=opt$layers)
}

v3Predict <- function(result, state, progress) {
  prep <- result$prepared
  cfg <- result$cfg
  opt <- cfg$volume
  levels <- v3Levels(prep$table,opt)
  absolute <- opt$target=="msl" || (opt$target=="auto" && opt$reference=="msl")
  n <- as.integer(cfg$resolution)
  if (n>100L || n!=cfg$resolution) stop("Choose a 3D grid size from 10 to 100.")
  axis <- function(a) seq(min(a),max(a),length.out=n)
  base <- expand.grid(x = axis(prep$table$x), y = axis(prep$table$y), KEEP.OUT.ATTRS=FALSE)
  xy <- as.matrix(base)
  sites <- as.matrix(prep$sites[,c("x","y")])
  inside <- rep(TRUE,nrow(xy))
  if (cfg$mask == "hull") {
    k <- grDevices::chull(sites)
    inside <- sp::point.in.polygon(xy[,1],xy[,2],sites[k,1],sites[k,2]) > 0
  } else if (cfg$mask == "distance") {
    if (!is.finite(cfg$max_distance) || cfg$max_distance <= 0) stop("Enter a positive horizontal mask distance.")
    inside <- FNN::get.knnx(sites,xy,k=1L)$nn.dist[,1] <= cfg$max_distance
  } else if (cfg$mask!="none") stop("Unknown horizontal mask.")
  if (!any(inside)) stop("No grid points inside this mask. Increase the grid resolution or mask distance.")
  ground <- v3Ground(prep,xy,opt)
  if (any(!is.finite(ground[inside]))) stop("The GeoTIFF has gaps inside the prediction mask. Check coverage or choose a smaller area.")
  ll <- v3Transform(xy,prep$crs,4326)
  base$longitude <- ll[,1]
  base$latitude <- ll[,2]
  base$ground_m <- ground
  base$in_mask <- inside
  cells <- rep(seq_len(nrow(base)),times=length(levels))
  grid <- base[cells,]
  rownames(grid) <- NULL
  grid$layer <- rep(seq_along(levels),each=nrow(base))
  grid$level_m <- levels[grid$layer]
  grid$up <- if (absolute) grid$level_m else grid$ground_m + grid$level_m
  grid$height_m <- grid$up-grid$ground_m
  grid$z_msl_m <- grid$up
  if (opt$terrain=="local") grid$ground_m <- grid$z_msl_m <- NA_real_
  if (opt$terrain=="sea") grid$ground_m <- grid$height_m <- NA_real_
  grid$outside_sample_z <- grid$up < min(prep$table$up)-1e-7 | grid$up > max(prep$table$up)+1e-7
  grid$model_prediction <- grid$variance <- NA_real_
  # Bound work per gstat call. Do not allocate a volume-by-samples distance matrix.
  index <- which(grid$in_mask)
  value <- variance <- rep(NA_real_,nrow(grid))
  starts <- seq.int(1L,length(index),by=2048L)
  for (j in seq_along(starts)) {
    a <- starts[j]
    idx <- index[a:min(a+2047L,length(index))]
    target <- v3Spatial(grid[idx,c("x","y","up")],prep$centre,opt$zfactor)
    ans <- gsPredict(prep$points,target,state,cfg)
    value[idx] <- ans$model_prediction
    variance[idx] <- ans$variance
    if (j%%max(1L,ceiling(length(starts)/40))==0L || j==length(starts))
      progress(sprintf("3D kriging | %s of %s locations", min(a+2047L,length(index)),length(index)),
               0.83+0.14*j/length(starts))
  }
  valid <- is.finite(value) & is.finite(variance) & variance >= -1e-8
  grid$model_prediction[valid] <- value[valid]
  grid$variance[valid] <- pmax(variance[valid],0)
  grid$sd_model <- sqrt(grid$variance)
  grid$prediction <- gsInverse(grid$model_prediction,cfg)
  grid$prediction[!is.finite(grid$prediction)] <- NA_real_
  if (!any(is.finite(grid$prediction))) stop("No valid 3D estimates. Check the neighbourhood, trend and model.")
  result$predictions <- grid
  result$volume <- list(levels=levels, absolute=absolute, base=base, n=n,
     failed=sum(inside)*length(levels)-sum(is.finite(grid$prediction)),
     outside=sum(grid$outside_sample_z & is.finite(grid$prediction),na.rm=TRUE))
  result$cfg$volume$file <- NULL
  result
}
