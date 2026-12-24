# Synthetic boreholes and air samples near Fort McMurray, Alberta. No field measurements.
set.seed(202612)
site <- expand.grid(i=0:13, j=0:11)
site$east <- (site$i-6.5)*75 + runif(nrow(site),-18,18)
site$north <- (site$j-5.5)*75 + runif(nrow(site),-18,18)
d <- merge(site, data.frame(z=seq(-180,150,by=30)),by=NULL)
x <- d$east
y <- d$north
h <- d$z
g <- 298+19*sin(x/183)+12*cos(y/139)+0.018*y
# A buried anomaly plus an elevated plume. Smooth fields with measurement noise.
f <- 15+60*exp(-((x+70)^2/92000+(y-55)^2/31000+(h+96)^2/2500))+
  37*exp(-((x-155)^2/25700+(y+85)^2/59000+(h-86)^2/1900))+
  4*sin(y/146+x/175)+rnorm(length(x),0,0.9)
example <- data.frame(Longitude=round(-111.39+x/61200,7),Latitude=round(56.72+y/111330,7),
  Height_m=h,Ground_m=round(g,3),Elevation_m=round(g,3)+h,Signal=round(f,4))
write.csv(example,"examples/Krigalith_3D_Alberta.csv",row.names=FALSE,quote=FALSE)
