v3Controls <- function() {
  conditionalPanel("input.dimension === '3D'", div(class="v3-config",
    selectInput("zReference","What does Z measure?",c("Signed height from ground (+ up)"="height",
      "Depth below ground (+ down)"="depth","Elevation above mean sea level"="msl")),
    selectInput("zUnits","Z column units",c("Metres"="m","International feet"="ft")),
    selectInput("terrain","Ground reference",c("Local zero (no sea-level datum)"="local",
      "Sea level only (ground unknown)"="sea",
      "Survey column (m above sea level)"="survey", "Ground GeoTIFF (metres)"="dem",
      "Known flat elevation (metres)"="flat")),
    conditionalPanel("input.terrain === 'sea'",helpText("Use sea-level elevations as Z. Ground is unknown. Only absolute elevations are available.")),
    conditionalPanel("input.terrain === 'survey'",uiOutput("groundSelector"),
      helpText("Between sites, ground is estimated from up to 8 nearby survey points.")),
    conditionalPanel("input.terrain === 'flat'",numericInput("groundM","Ground above mean sea level (m)",0)),
    conditionalPanel("input.terrain === 'dem'",fileInput("demFile","Ground GeoTIFF",accept=c(".tif",".tiff")),
      helpText("Use a georeferenced first band in metres above the same sea-level datum as your survey.")),
    conditionalPanel("input.terrain === 'local'",helpText("Local zero treats all ground as flat. For real terrain or sea-level data choose another reference.")),
    selectInput("volumeTarget","Predict at",c("Full sampled range"="auto","Underground to ground"="below",
      "Ground surface only"="surface","Ground to atmosphere"="above",
      "Custom heights from ground"="relative","Custom sea-level elevations"="msl")),
    conditionalPanel("['below','above'].includes(input.volumeTarget)",
      numericInput("vExtent","Distance from ground (m)",150,min=0.01)),
    conditionalPanel("['relative','msl'].includes(input.volumeTarget)",div(class="v3-split",
      numericInput("vLow","Lower (m)",-100), numericInput("vHigh","Upper (m)",100))),
    conditionalPanel("input.volumeTarget !== 'surface'",
      sliderInput("vLayers","Vertical levels",min=2,max=41,value=12,step=1)),
    sliderInput("vGrid","Horizontal grid per axis",min=10,max=100,value=32,step=2),
    textOutput("vCount"),
    numericInput("zFactor","Vertical distance multiplier",1,min=0.01,max=1000,step=0.25),
    helpText("1 gives equal weight to a metre on every axis. At 3, a vertical metre counts as three metres when fitting and predicting."),
    selectInput("vFolds","3D validation split",c("Hold out entire X/Y sites"="sites",
      "Spatial clusters (XYZ)"="spatial","Random XYZ samples"="random")),
    helpText("Prediction masks use horizontal distance. Match vertical datums before upload. All output heights use metres.")
  ))
}

v3Options <- function(input) {
  if (!identical(input$dimension,"3D")) return(NULL)
  list(terrain=input$terrain,reference=input$zReference,zcol=input$zcol,units=input$zUnits,
    zfactor=input$zFactor, target=input$volumeTarget,
    groundcol=if (input$terrain=="survey") input$groundcol,
    ground=if (input$terrain=="flat") input$groundM,
    file=if (input$terrain=="dem") input$demFile,
    extent=if (input$volumeTarget %in% c("below","above")) input$vExtent,
    low=if (input$volumeTarget %in% c("relative","msl")) input$vLow,
    high=if (input$volumeTarget %in% c("relative","msl")) input$vHigh,
    layers=if (input$volumeTarget!="surface") input$vLayers else 1L,
    fold_type=input$vFolds, resolution=input$vGrid)
}

v3Payload <- function(r) {
  if (is.null(r) || is.null(r$volume)) return(list(empty=TRUE))
  info <- r$volume
  base <- info$base
  g <- r$predictions
  cfg <- r$cfg$volume
  obs <- r$prepared$table
  obs <- obs[gsSampleIndex(nrow(obs),10000L,r$cfg$seed),]
  # Send horizontal positions once, and only two numerical arrays per level.
  list(n=info$n,levels=as.list(info$levels), absolute=info$absolute, terrain=cfg$terrain,
    x=unique(base$x),y=unique(base$y),ground=base$ground_m,mask=base$in_mask,
    lon=base$longitude,lat=base$latitude,p=g$prediction,s=g$sd_model,
    label=r$prediction_label,model=gsModelNames[[r$model]],multiplier=cfg$zfactor,
    count=sum(is.finite(g$prediction)),outside=info$outside,failed=info$failed,
    obs=list(x=obs$x,y=obs$y,z=obs$up,value=obs$value,total=nrow(r$prepared$table)))
}

v3Export <- function(r) {
  tab <- r$predictions
  tab$up <- NULL
  opt <- r$cfg$volume
  tab$level_reference <- if (r$volume$absolute) "MSL" else "ground"
  tab$ground_source <- opt$terrain
  tab$vertical_multiplier <- opt$zfactor
  tab$model <- r$model
  tab$method <- r$cfg$method
  tab$transform <- r$cfg$transform
  work <- r$prepared$crs
  tab$xy_crs <- if (!is.na(work$epsg)) paste0("EPSG:",work$epsg) else work$proj4string
  tab
}
