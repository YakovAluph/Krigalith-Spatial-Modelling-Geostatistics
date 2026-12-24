source("global.R")
local({
  error <- function(code, pattern){
    result <- tryCatch(force(code),error=identity)
    stopifnot(inherits(result,"error"),grepl(pattern,conditionMessage(result)))
  }
  set.seed(81)
  d <- expand.grid(e=seq(440000,440250,by=50),n=seq(6250000,6250200,by=50),h=c(-60,-30,0,30,60))
  d$g <- 303+(d$e-440000)*.04+(d$n-6250000)*.06
  d$alt <- d$g + d$h
  d$signal <- 15+sin(d$h/40)*4+cos((d$e-440000)/170)*2+rnorm(nrow(d),sd=.12)
  d$secondary <- d$signal+rnorm(nrow(d))
  d$ft <- d$h/.3048
  d$depth <- -d$h
  cfg <- list(method="OK",transform="raw",selected_model="Nug",criterion="SSE",nmax=18L,
    fit_max=150L,bins=9L,cutoff_fraction=1,run_cv=TRUE,nfold=3L,cv_max=120L,
    fold_type="sites",seed=42L,resolution=12L,mask="hull",max_distance=1000,quick_preview=FALSE,
    volume=list(terrain="survey",reference="height",target="auto",layers=5,zcol="h",groundcol="g",zfactor=2,units="m"))
  a <- list(xcol="e",ycol="n",valcol="signal",crs_wkt=sf::st_crs(32612)$wkt,scale=1,threshold=16,secondary="secondary")
  prep <- function(data=d,config=cfg,...) {
    config$volume <- modifyList(config$volume,list(...))
    v3Prepare(data,a,config)
  }
  p <- prep()
  stopifnot(nrow(p$table)==nrow(d),ncol(sp::coordinates(p$points))==3L,nrow(p$sites)==30L,
    max(abs(sp::coordinates(p$points)[,3]-2*(d$alt-mean(d$alt))))<1e-9)
  dup <- d[1,];dup$signal <- dup$signal+10
  m <- prep(rbind(d,dup))
  stopifnot(nrow(m$table)==nrow(d),m$duplicates==1,abs(m$table$value[1]-d$signal[1]-5)<1e-9)
  msl <- prep(reference="msl",zcol="alt")
  ft <- prep(units="ft",zcol="ft")
  dep <- prep(data=d[d$h<=0,],reference="depth",zcol="depth")
  stopifnot(all.equal(p$table$up,msl$table$up),all.equal(p$table$up,ft$table$up),
            all.equal(dep$table$up,d$alt[d$h<=0]))
  error(prep(terrain="local",reference="msl"),"Sea-level")
  error(prep(zcol="signal"),"distinct")
  error(prep(reference="depth",zcol="depth"),"positive down")
  error(prep(data=d[d$h==0,],terrain="flat",ground=0),"spanning a volume")
  error(prep(zfactor=0),"multiplier")
  error(prep(data=transform(d,g=g+ifelse(h>20,10,0))),"disagree")
  # Independent ordinary kriging reference: explicitly solve the covariance system.
  target <- data.frame(x=c(440097,440097),y=c(6250110,6250110),up=c(267,353))
  new <- v3Spatial(target,p$centre,2)
  v <- gstat::vgm(2.8,"Exp",110,nugget=0.12)
  check <- cfg; check$nmax <- nrow(d)
  pred <- gsPredict(p$points,new,list(model=v),check)
  co <- sp::coordinates(p$points)
  cov <- function(dist) 2.8*exp(-dist/110)
  C <- cov(as.matrix(stats::dist(co)))+diag(.12,nrow(d))
  aug <- rbind(cbind(C,1),c(rep(1,nrow(d)),0))
  for(i in seq_len(2)){
    c0 <- cov(sqrt(rowSums(sweep(co,2,sp::coordinates(new)[i,])^2)))
    w <- solve(aug,c(c0,1))
    stopifnot(abs(sum(w[seq_len(nrow(d))]*d$signal)-pred$model_prediction[i])<1e-7,
              abs(2.92-sum(w*c(c0,1))-pred$variance[i])<1e-7)
  }
  stopifnot(abs(diff(pred$model_prediction))>3)
  cat("Independent 3D ordinary kriging mean and variance match the direct covariance solve.\n")
  for(method in c("OK","SK","UK","IK","CK")){
    c3 <- cfg;c3$method <- method
    r <- gsRun(prep(config=c3),c3)
    stopifnot(nrow(r$predictions)==720L,nrow(r$cv)==120L,gsMetrics(r$cv)$CV_coverage==1,
      all(is.finite(r$predictions$prediction)),all(r$predictions$variance>=0),
      all(c("height_m","z_msl_m") %in% names(r$cv)),
      all(tapply(r$folds,interaction(d$e,d$n),function(v) length(unique(v)))==1))
    if(method=="IK")stopifnot(all(r$predictions$prediction>=0 & r$predictions$prediction<=1))
    cat("3D",method,"predictions and site-grouped validation passed.\n")
  }
  # Raster resampling, including normalised coordinates in a different horizontal CRS.
  file <- tempfile(fileext=".tif")
  on.exit(unlink(file),add=TRUE)
  raster <- terra::rast(nrows=40,ncols=40,xmin=439900,xmax=440350,ymin=6249900,ymax=6250300,crs="EPSG:32612")
  terra::values(raster)<- 313
  terra::writeRaster(raster,file,overwrite=TRUE)
  dem <- cfg;dem$volume$terrain <- "dem";dem$volume$file <- list(name="ground.tif",datapath=file)
  terrain <- gsRun(prep(config=dem),dem)
  stopifnot(all(abs(terrain$predictions$ground_m-313)<1e-6),is.null(terrain$cfg$volume$file))
  for(mode in c("below","surface","above","relative","msl","auto")){
    c3 <- cfg;c3$volume <- modifyList(cfg$volume,list(target=mode,extent=90,low=if(mode=="msl")250 else -75,high=if(mode=="msl")405 else 75))
    r <- gsRun(p,c3)
    t <- v3Export(r)
    stopifnot(nrow(t)==144*(if(mode=="surface")1 else 5),all(is.finite(t$longitude)),all(is.finite(t$latitude)),
      max(abs(t$ground_m+t$height_m-t$z_msl_m))<1e-9,length(v3Payload(r)$p)==nrow(t))
    if(mode=="below")stopifnot(max(t$height_m)<=0,min(t$height_m)==-90)
    if(mode=="above")stopifnot(min(t$height_m)>=0,max(t$height_m)==90)
    if(mode=="surface")stopifnot(all(t$height_m==0))
    if(mode=="msl")stopifnot(all(t$level_m==t$z_msl_m),r$volume$outside>0)
  }
  sea <- cfg;sea$volume <- modifyList(cfg$volume,list(terrain="sea",zcol="alt",reference="msl"))
  result <- gsRun(prep(config=sea),sea)
  out <- v3Export(result)
  stopifnot(all(is.na(out$ground_m)),all(is.na(out$height_m)),all(out$level_m==out$z_msl_m),
    all(is.na(result$cv$height_m)),all(is.finite(result$cv$z_msl_m)))
  invisible(ggplot2::ggplot_build(gsSpatialScatter(result)))
  invisible(ggplot2::ggplot_build(gsCVResidualPlot(result)))
  error(prep(config=sea,target="below"),"Sea level alone")
  c3 <- cfg;c3$volume$terrain <- "local";c3$mask <- "distance";c3$max_distance <- 5
  t <- v3Export(gsRun(prep(config=c3),c3))
  stopifnot(all(is.na(t$z_msl_m)),all(is.na(t$ground_m)),any(t$in_mask),any(!t$in_mask),all(is.na(t$prediction[!t$in_mask])))
  ll <- v3Transform(d[,c('e','n')],32612,4326)
  w <- d;w$e <- ll[,1];w$n <- ll[,2];a$crs_wkt <- sf::st_crs(4326)$wkt
  e <- prep(w)
  stopifnot(abs(diff(range(e$table$x))-250)<10,abs(diff(range(e$table$y))-200)<10)
  stopifnot(all(abs(prep(w,config=dem)$table$ground-313)<1e-6))
  geo <- sf::st_as_sf(w,coords=c("e","n","alt"),crs=4326)
  geo <- uploadPointsToTable(geo)
  stopifnot(all(geo$z==d$alt))
  cat("3D height, depth, sea level, terrain, GeoJSON, masks and export checks passed.\n")
})
