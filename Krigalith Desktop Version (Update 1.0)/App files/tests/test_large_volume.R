# Optional memory-intensive regression test. Run from app with Rscript tests/test_large_volume.R.
# Compare the batched grid with one gstat call for all locations within the hull.
source("global.R")
dat <- readUploadedData("examples/Krigalith_3D_Alberta.csv","test.csv")
cfg <- list(method="OK", transform="raw", selected_model="Sph", criterion="SSE",nmax=32L,
fit_max=1500L, bins=15L, cutoff_fraction=1, run_cv=FALSE,nfold=5L,cv_max=500L, fold_type="sites",seed=42L,
resolution=100L, mask="hull",max_distance=1000,quick_preview=FALSE,
volume=list(terrain="survey",reference="height",target="auto",layers=41,zcol="Height_m",groundcol="Ground_m",zfactor=3,units="m"))
args <- list(xcol="Longitude",ycol="Latitude",valcol="Signal",crs_wkt=sf::st_crs(4326)$wkt,scale=1)
p <- v3Prepare(dat,args,cfg)
t <- system.time(s <- gsRun(p,cfg))
stopifnot(!is.null(s$volume), nrow(s$predictions)==410000, s$volume$failed==0L)
v <- s$predictions
print(t)
cat("finite",sum(is.finite(v$prediction)),"masked",sum(!v$in_mask),"result MB",as.numeric(object.size(s))/1e6,"\n")
index <- which(v$in_mask)
ref <- gsPredict(s$prepared$points,v3Spatial(v[index,],s$prepared$centre,s$cfg$volume$zfactor),s$fits$Sph,s$cfg)
stopifnot(length(index)==389951L,all.equal(ref$model_prediction,v$model_prediction[index]),all.equal(ref$variance,v$variance[index]))
cat("Largest 3D grid and non-batched reference checks passed.\n")
