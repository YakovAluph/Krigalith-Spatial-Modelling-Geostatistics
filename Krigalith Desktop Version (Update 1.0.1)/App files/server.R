library(shiny)
library(shinyjs)
library(ggplot2)
library(leaflet)
library(DT)


shinyServer(function(input, output, session) {
  # Start/Enter reveals the existing workspace and notifies Shiny's visibility system.
  observeEvent(input$krigalith_started, {
    req(isTRUE(input$krigalith_started))
    shinyjs::show("krigalith-app")
  })

  errorMsg <- reactiveVal(NULL)
  analysisResult <- reactiveVal(NULL)
  uploadVersion <- reactiveVal(0L)
  loadedUpload <- reactiveVal(NULL)
  activeJob <- reactiveVal(NULL)
  jobMessage <- reactiveVal(NULL)
  # Only plot presentation depends on nightMode; analysis settings/results do not.
  displayPlot <- function(plot) gsDisplayPlot(plot, isTRUE(input$nightMode))

  finishJobUI <- function() {
    shinyjs::hide("analysisProgress")
    shinyjs::enable("plotBtn")
    shinyjs::enable("stopAnalysis")
  }
  cancelAnalysis <- function(message = "Analysis stopped. Your file and settings are retained. Adjust the settings and run again.") {
    job <- isolate(activeJob())
    if (is.null(job)) return(invisible(TRUE))
    # Even if an OS refuses a kill request, never publish this run's results.
    job$discard <- TRUE
    activeJob(job)
    stopped <- tryCatch({ gsStopJob(job); TRUE }, error = function(e) {
      errorMsg(conditionMessage(e))
      shinyjs::enable("stopAnalysis")
      FALSE
    })
    if (!stopped) return(invisible(FALSE))
    # Detach the cancelled run before accepting any later result.
    activeJob(NULL)
    analysisResult(NULL)
    jobMessage(message)
    finishJobUI()
    invisible(TRUE)
  }
  observeEvent(input$stopAnalysis, { cancelAnalysis() }, ignoreInit = TRUE, priority = 100)
  session$onSessionEnded(function() {
    job <- isolate(activeJob())
    if (!is.null(job)) try(gsStopJob(job), silent = TRUE)
    activeJob(NULL)
    analysisResult(NULL)
    loadedUpload(NULL)
  })

  # Short polling leaves the Shiny event loop free for Stop, settings and uploads.
  observe({
    job <- activeJob()
    if (is.null(job)) return()
    invalidateLater(200, session)
    tryCatch({
      progress <- gsReadJobProgress(job)
      if (!is.null(progress)) session$sendCustomMessage("krigalith-progress", progress)
      if (job$process$is_alive()) return()
      if (isTRUE(job$discard)) {
        try(job$process$get_result(), silent = TRUE)
        activeJob(NULL)
        gsRemoveJobFiles(job)
        errorMsg(NULL)
        jobMessage("The stopped run has ended. Its results were discarded; your file and settings are retained.")
        finishJobUI()
        return()
      }
      result <- gsCollectJob(job)
      activeJob(NULL)
      gsRemoveJobFiles(job)
      analysisResult(result)
      jobMessage("Analysis complete.")
      finishJobUI()
      updateTabsetPanel(session, "resultsTabs", selected = if (!is.null(result$volume)) "Kriging Prediction" else "Variogram")
      if (!is.null(result$volume)) session$sendCustomMessage("v3-focus",TRUE)
    }, error = function(e) {
      # A startup failure, invalid model or unexpected worker exit is recoverable.
      if (cancelAnalysis(NULL)) {
        errorMsg(paste("Analysis:", conditionMessage(e)))
        jobMessage(NULL)
      }
    })
  }, priority = -10)

  output$jobStatus <- renderUI({
    message <- jobMessage()
    if (!is.null(message)) div(class = "krigalith-job-message", role = "status", message)
  })

  output$fileInputUI <- renderUI({
    uploadVersion()
    fileInput("file", NULL, accept = uploadExtensions)
  })
  observeEvent(input$file, {
    if (!is.null(input$file) || !isTRUE(isolate(loadedUpload())$demo)) loadedUpload(input$file)
  }, ignoreNULL = FALSE, priority = 100)

  output$volumeWelcome <- renderUI({
    if (is.null(loadedUpload())) div(class="v3-welcome",
      tags$small("KRIGALITH   /   FULL EDITION"),h2("Explore a volume"),
      p("Choose a table with X, Y, Z and a measurement. Each sample should have its own row."),
      p("To try the workflow, load the simulated Alberta survey on the left and press Run Analysis. The example includes both a buried anomaly and a plume above ground."))
  })
  observeEvent(input$loadVolumeDemo, {
    if (!cancelAnalysis(NULL)) return()
    jobMessage(NULL)
    uploadVersion(uploadVersion()+1L)
    path <- normalizePath("examples/Krigalith_3D_Alberta.csv")
    loadedUpload(list(name=basename(path),datapath=path,demo=TRUE))
    updateRadioButtons(session,"dimension",selected="3D")
    updateRadioButtons(session,"coordType",selected="longlat")
    updateRadioButtons(session,"krigingType",selected="OK")
    for (item in list(c("terrain","survey"),c("zReference","height"),c("zUnits","m"),c("volumeTarget","auto"),
         c("vFolds","sites"),c("modelType","Auto"),c("dataTransform","raw"),c("selectionCriterion","CV_RMSE"),c("predictionMask","hull")))
      updateSelectInput(session,item[1],selected=item[2])
    updateNumericInput(session,"zFactor",value=3)
    updateSliderInput(session,"vGrid",value=32)
    updateSliderInput(session,"vLayers",value=12)
    updateCheckboxInput(session,"runCV",value=TRUE)
    updateCheckboxInput(session,"quickPreview",value=FALSE)
    updateNumericInput(session,"cvFolds",value=5)
    updateNumericInput(session,"nmax",value=40)
    updateNumericInput(session,"fitMax",value=1500)
    updateNumericInput(session,"cvMax",value=500)
    updateNumericInput(session,"cvSeed",value=42)
    updateSliderInput(session,"lagBins",value=15)
    updateSliderInput(session,"cutoffFraction",value=1)
  })
  # Publish only changes to the effective settings. During demo setup, the
  # dynamically created ground selector can arrive after the other columns.
  # Its first default value must not cancel a job that already uses it.
  volumeOptions <- reactiveVal(NULL)
  observe({
    opt <- v3Options(input)
    if (identical(opt$terrain, "survey") && is.null(opt$groundcol) &&
        isTRUE(loadedUpload()$demo)) opt$groundcol <- "Ground_m"
    volumeOptions(opt)
  }, priority = 80)
  output$vCount <- renderText({
    opt <- volumeOptions()
    req(opt)
    sprintf("%s grid locations before masking", format(opt$resolution^2*opt$layers,big.mark=",",scientific=FALSE))
  })
  output$groundSelector <- renderUI({
    req(userData())
    choices <- c("Choose ground elevation"="",stats::setNames(names(userData()),uploadColumnLabels(userData())))
    selectizeInput("groundcol","Surveyed ground elevation (m)",choices,selected=if (isTRUE(loadedUpload()$demo)) "Ground_m" else "")
  })
  # Bind the survey column in the same update as the XYZ selectors.
  outputOptions(output, "groundSelector", suspendWhenHidden = FALSE)
  output$rasterCRSUI <- renderUI({
    req(loadedUpload())
    if (tolower(tools::file_ext(loadedUpload()$name)) %in% c("asc", "ascii", "tif", "tiff")) {
      tagList(h5("Raster source CRS (only if missing from the file)"),
        projectionControls("raster", allow_geographic = TRUE),
        helpText("Embedded raster CRS takes precedence. Imported raster/GeoJSON X/Y are converted to WGS84 longitude/latitude."))
    }
  })

  userData <- reactive({
    file <- loadedUpload()
    if (is.null(file)) return(NULL)
    errorMsg(NULL)
    tryCatch(readUploadedData(file$datapath, file$name,
      raster_crs = function() projectionCRSFromInputs(input, "raster", allow_geographic = TRUE)$wkt),
      error = function(e) { errorMsg(paste("Upload:", conditionMessage(e))); NULL })
  })

  output$fileLoaded <- renderUI({
    req(loadedUpload())
    data <- userData()
    if (is.null(data)) return(NULL)
    count <- function(n) format(n, big.mark = ",", scientific = FALSE, trim = TRUE)
    div(class = "krigalith-file-loaded", role = "status",
      icon("check-circle", `aria-hidden` = "true"),
      tags$span(tags$strong("File loaded: "), loadedUpload()$name,
        sprintf(" (%s rows \u00d7 %s columns)", count(nrow(data)), count(ncol(data)))))
  })

  observeEvent(userData(), {
    analysisResult(NULL)
    if (!is.null(attr(userData(), "upload_xy"))) {
      updateRadioButtons(session, "coordType", selected = "longlat")
      updateSelectInput(session, "coordinateScale", selected = "1")
    }
  })

  selectedInputCRS <- reactive({
    if (identical(input$coordType, "longlat")) return(sf::st_crs(4326))
    if (!identical(input$coordType, "projected")) stop("Choose the coordinate type.")
    imported <- if (is.null(loadedUpload())) NULL else attr(userData(), "upload_xy")
    if (!is.null(imported) && identical(c(input$xcol, input$ycol), imported))
      stop("Generated raster/GeoJSON X/Y are WGS84; select Longitude/Latitude.")
    projectionCRSFromInputs(input, "source")
  })

  output$sourceCRSInfo <- renderUI({
    tryCatch({
      crs <- selectedInputCRS()
      helpText(paste0("Coordinate CRS: ", crs$Name,
        if (!is.na(crs$epsg)) paste0(" (EPSG:", crs$epsg, ")") else ""))
    }, error = function(e) div(style = "color: #a94442;", conditionMessage(e)))
  })

  output$fileRequiredMsg <- renderUI({
    if (is.null(loadedUpload())) div(style = "color: #a94442;", "Upload a dataset to begin.")
  })
  output$dataWarning <- renderUI({
    message <- errorMsg()
    if (!is.null(message)) div(style = "color: #a94442; font-weight: bold;", message)
  })

  output$dataPreview <- DT::renderDT({
    req(userData())
    DT::datatable(userData(), colnames = uploadColumnLabels(userData()), rownames = FALSE,
      escape = TRUE, options = list(pageLength = 25, scrollX = TRUE,
        lengthMenu = list(c(25, 50, 100, -1), c("25", "50", "100", "All"))))
  })

  output$columnSelectors <- renderUI({
    req(userData())
    cols <- names(userData())
    choices <- c("Please choose variable" = "", stats::setNames(cols, uploadColumnLabels(userData())))
    demo <- isTRUE(loadedUpload()$demo)
    xy <- if (demo) c("Longitude","Latitude") else attr(userData(), "upload_xy")
    tagList(
      selectizeInput("xcol", "X Coordinate (Longitude/Easting)", choices,
        selected = if (is.null(xy)) "" else xy[1]),
      selectizeInput("ycol", "Y Coordinate (Latitude/Northing)", choices,
        selected = if (is.null(xy)) "" else xy[2]),
      conditionalPanel("input.dimension === '3D'", selectizeInput("zcol","Z coordinate",choices,
        selected=if (demo) "Height_m" else if (!is.null(xy) && "z" %in% cols) "z" else "")),
      selectizeInput("valcol", "Measurement", choices,selected=if(demo) "Signal" else ""),
      conditionalPanel("input.krigingType === 'CK'",
        selectizeInput("secondaryVar", "Secondary variable", choices)))
  })

  selectedLabel <- reactive({
    req(userData(), input$valcol)
    labels <- stats::setNames(uploadColumnLabels(userData()), names(userData()))
    unname(labels[input$valcol])
  })
  observeEvent(list(userData(), input$valcol), {
    req(userData(), input$valcol)
    values <- suppressWarnings(as.numeric(as.character(userData()[[input$valcol]])))
    values <- values[is.finite(values)]
    if (length(values)) updateNumericInput(session, "ikThreshold", value = stats::median(values))
  })

  # Results are snapshots of a Run Analysis click, not reactive recomputations.
  # Changing EDA options or toggling map layers never refits a variogram.
  observeEvent(list(input$dimension, volumeOptions(), userData(), input$xcol, input$ycol, input$valcol, if (identical(input$krigingType, "CK")) input$secondaryVar else NULL,
    input$coordType, input$sourceProjection, input$sourceUtmDatum, input$sourceUtmZone,
    input$sourceUtmHemisphere, input$sourceEPSG, input$coordinateScale, input$modelType,
    input$krigingType, input$dataTransform, if (identical(input$krigingType, "IK")) input$ikThreshold else NULL, input$gridResolution,
    input$nmax, input$fitMax, input$lagBins, input$cutoffFraction, input$runCV,
    input$cvFolds, input$cvMax, input$cvType, input$cvSeed, input$selectionCriterion,
    input$predictionMask, input$maxMaskDistance, input$quickPreview), {
      cancelAnalysis("Settings or data changed; the previous analysis was stopped. Press Run Analysis to use the current settings.")
      analysisResult(NULL)
    if (identical(jobMessage(),"Analysis complete.")) jobMessage(NULL)
  }, ignoreInit = TRUE, priority = 50)

  observeEvent(input$resetBtn, {
    if (!cancelAnalysis(NULL)) return()
    analysisResult(NULL)
    jobMessage(NULL)
    errorMsg(NULL)
    loadedUpload(NULL)
    shinyjs::reset("appForm")
    updateRadioButtons(session,"dimension",selected="2D")
    uploadVersion(uploadVersion() + 1L)
    updateRadioButtons(session, "coordType", selected = "longlat")
    resetProjectionInputs(session, "source")
    resetProjectionInputs(session, "raster")
    updateSelectInput(session, "coordinateScale", selected = "1")
    updateSelectInput(session, "modelType", selected = "Auto")
    updateRadioButtons(session, "krigingType", selected = "OK")
    updateSelectInput(session, "dataTransform", selected = "raw")
  }, priority = 100)

  observeEvent(input$plotBtn, {
    if (!is.null(activeJob())) return()
    errorMsg(NULL)
    analysisResult(NULL)
    jobMessage(NULL)
    req(userData())
    tryCatch({
      crs <- selectedInputCRS()
      scale <- if (identical(input$coordType, "longlat")) 1 else as.numeric(input$coordinateScale)
      cfg <- list(method = input$krigingType, transform = input$dataTransform,
        selected_model = input$modelType, criterion = input$selectionCriterion,
        nmax = input$nmax, fit_max = input$fitMax, bins = input$lagBins,
        cutoff_fraction = input$cutoffFraction, run_cv = isTRUE(input$runCV),
        nfold = input$cvFolds, cv_max = input$cvMax, fold_type = input$cvType,
        seed = input$cvSeed, resolution = input$gridResolution,
        mask = input$predictionMask, max_distance = input$maxMaskDistance,
        quick_preview = isTRUE(input$quickPreview))
      cfg$volume <- volumeOptions()
      if (!is.null(cfg$volume)) {
        cfg$resolution <- cfg$volume$resolution
        cfg$fold_type <- cfg$volume$fold_type
      }
      snapshot <- list(data = userData(), cfg = cfg,
        prepare = list(xcol = input$xcol, ycol = input$ycol, valcol = input$valcol,
          crs_wkt = crs$wkt, scale = scale, threshold = input$ikThreshold,
          secondary = input$secondaryVar))
      job <- gsStartJob(snapshot)
      activeJob(job)
      shinyjs::disable("plotBtn")
      shinyjs::enable("stopAnalysis")
      shinyjs::show("analysisProgress")
      session$sendCustomMessage("krigalith-progress", list(value = 0.01,
        detail = "Starting analysis", reveal = TRUE))
    }, error = function(e) {
      errorMsg(paste("Analysis:", conditionMessage(e)))
      finishJobUI()
    })
  })

  resultForPlot <- reactive({
    result <- analysisResult()
    validate(need(!is.null(result), "Choose the data columns and settings, then press Run Analysis."))
    result
  })

  output$analysisStatus <- renderUI({
    result <- analysisResult()
    if (is.null(result)) return(helpText("Exploration plots update with your selected measurement. Press Run Analysis for variograms, validation and kriging."))
    tagList(
      if (!is.null(result$cfg$volume)) helpText("3D distances use east, north and scaled elevation. Directional plots group pairs by horizontal azimuth."),
      h4(paste(gsModelNames[[result$model]], "|", result$cfg$method)),
      p(sprintf("%s distinct locations; %s invalid rows removed; %s duplicate locations averaged. Variogram uses %s locations.",
        nrow(result$prepared$table), result$prepared$dropped, result$prepared$duplicates, result$fit_n)),
      p(paste("Transformation:", result$cfg$transform, "| Prediction:", result$prediction_label)),
      if (result$model == "Nug") helpText("The selected nugget baseline indicates no spatial continuity supported by this comparison."))
  })

  observeEvent(input$dimension, {
    if (!is.null(loadedUpload()) && identical(input$dimension,"3D") &&
        identical(input$resultsTabs,"Voronoi Diagram"))
      updateTabsetPanel(session,"resultsTabs",selected="Data exploration")
  },ignoreInit=TRUE)
  output$mainTabs <- renderUI({
    req(loadedUpload())
    tabsetPanel(id = "resultsTabs",
      tabPanel("Data exploration",
        selectInput("edaView", "Distribution view", c("Raw values" = "raw", "log(1 + value)" = "log1p", "Raw and log side by side" = "both")),
        sliderInput("histBins", "Histogram bins", min = 5, max = 100, value = 30),
        plotOutput("histogramPlot", height = 350), plotOutput("densityPlot", height = 350),
        uiOutput("countSelector"), plotOutput("countPlot", height = 450),
        downloadButton("downloadHistogram", "Save histogram")),
      tabPanel("Variogram", uiOutput("analysisStatus"),
        plotOutput("variogramPlot", height = 450), DTOutput("modelComparison"),
        helpText("Range parameters differ by model family and are not interchangeable effective ranges. Fitting warnings are retained in the table."),
        plotOutput("pairCountPlot", height = 300), plotOutput("directionalPlot", height = 400),
        downloadButton("downloadModels", "Download model comparison")),
      tabPanel("Cross-validation",
        helpText("The variogram (and co-kriging model, when used) is refitted in every training fold. Held-out locations are removed from both variables. Model selection and diagnostics share folds, so these are not independent test-set scores."),
        DTOutput("cvMetrics"), plotOutput("cvObservedPlot", height = 430),
        plotOutput("cvQQPlot", height = 400), plotOutput("cvResidualPlot", height = 450),
        downloadButton("downloadCV", "Download held-out predictions")),
      tabPanel("Kriging Prediction",
        conditionalPanel("input.dimension === '3D'",
          tags$div(class="v3-shell",id="v3Scene",role="region",`aria-label`="3D kriging explorer"),
          downloadButton("downloadVolume","Download full XYZ grid")),
        conditionalPanel("input.dimension !== '3D'",plotOutput("krigingPlot", height = 480), plotOutput("uncertaintyPlot", height = 400),
        h4("Interactive map"),
        helpText("Use the layer control to show the kriging surface, predicted point scatter, observed samples or uncertainty. Home restores the initial view. The expand button enters/exits full screen; Esc also exits."),
        uiOutput("mapNotes"), leafletOutput("krigingMap", height = 600),
        downloadButton("downloadPredictions", "Download prediction grid"))),
      tabPanel("Spatial scatter", plotOutput("spatialScatterPlot", height = 550)),
      tabPanel("Voronoi Diagram", plotOutput("voronoiPlot", height = 600)),
      tabPanel("Uploaded Data", DTOutput("dataPreview")))
  })

  output$v3Scene <- shiny::createRenderFunction(
    function() v3Payload(analysisResult()),function(value,session,name,...) value,
    function(outputId) tags$div(id=outputId,class="v3-shell"))
  output$downloadVolume <- downloadHandler(filename=function() "Krigalith_3D_grid.csv",content=function(file) {
    result <- resultForPlot()
    req(result$volume)
    data.table::fwrite(v3Export(result),file)
  })

  distribution <- reactive({
    req(userData(), input$valcol, input$edaView)
    tryCatch(gsDistribution(userData()[[input$valcol]], input$edaView),
      error = function(e) validate(need(FALSE, conditionMessage(e))))
  })
  output$histogramPlot <- renderPlot({
    values <- distribution()
    label <- selectedLabel()
    displayPlot(gsHistogram(values, input$histBins, label))
  }, bg = "transparent")
  output$densityPlot <- renderPlot({
    values <- distribution()
    label <- selectedLabel()
    displayPlot(tryCatch(gsDensity(values, label), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$countSelector <- renderUI({
    req(userData())
    cols <- names(userData())
    selectInput("countColumn", "Count by column", stats::setNames(cols, uploadColumnLabels(userData())),
      selected = if (length(input$valcol) == 1L && input$valcol %in% cols) input$valcol else cols[1])
  })
  output$countPlot <- renderPlot({
    req(userData(), input$countColumn)
    labels <- stats::setNames(uploadColumnLabels(userData()), names(userData()))
    displayPlot(tryCatch(gsCountPlot(gsCountTable(userData()[[input$countColumn]]), labels[[input$countColumn]]),
      error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")

  output$variogramPlot <- renderPlot(displayPlot(gsVariogramPlot(resultForPlot())), bg = "transparent")
  output$pairCountPlot <- renderPlot(displayPlot(gsPairCountPlot(resultForPlot())), bg = "transparent")
  output$directionalPlot <- renderPlot({
    displayPlot(tryCatch(gsDirectionalPlot(resultForPlot()), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$modelComparison <- DT::renderDT({
    tab <- resultForPlot()$comparison
    for (column in names(tab)) if (is.numeric(tab[[column]])) tab[[column]] <- signif(tab[[column]], 5)
    DT::datatable(tab, rownames = FALSE, escape = TRUE, options = list(scrollX = TRUE, pageLength = 10))
  })
  output$cvMetrics <- DT::renderDT({
    result <- resultForPlot()
    validate(need(!is.null(result$cv), "Enable cross-validation and run the analysis."))
    DT::datatable(gsMetrics(result$cv), rownames = FALSE, options = list(dom = "t", scrollX = TRUE))
  })
  output$cvObservedPlot <- renderPlot({
    displayPlot(tryCatch(gsCVObservedPlot(resultForPlot()), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$cvQQPlot <- renderPlot({
    displayPlot(tryCatch(gsCVQQPlot(resultForPlot()), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$cvResidualPlot <- renderPlot({
    displayPlot(tryCatch(gsCVResidualPlot(resultForPlot()), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$krigingPlot <- renderPlot({
    req(is.null(resultForPlot()$cfg$volume))
    displayPlot(tryCatch(gsPredictionPlot(resultForPlot()), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$uncertaintyPlot <- renderPlot({
    req(is.null(resultForPlot()$cfg$volume))
    displayPlot(tryCatch(gsPredictionPlot(resultForPlot(), TRUE), error = function(e) validate(need(FALSE, conditionMessage(e)))))
  }, bg = "transparent")
  output$spatialScatterPlot <- renderPlot(displayPlot(gsSpatialScatter(resultForPlot())), bg = "transparent")

  mapData <- reactive({
    result <- resultForPlot()
    req(is.null(result$cfg$volume))
    validate(need(!is.null(result$predictions), "Disable Quick Preview and run the analysis to render the kriging map."))
    grid <- result$predictions
    grid <- grid[is.finite(grid$prediction), ]
    # Limit display-only point layers; the raster and CSV retain every cell.
    indices <- gsSampleIndex(nrow(grid), 10000L, result$cfg$seed)
    pred <- sf::st_transform(sf::st_as_sf(grid[indices, ], coords = c("x", "y"),
      crs = result$prepared$crs, remove = FALSE), 4326)
    observed <- result$prepared$table
    obs_indices <- gsSampleIndex(nrow(observed), 10000L, result$cfg$seed)
    obs <- sf::st_transform(sf::st_as_sf(observed[obs_indices, ], coords = c("x", "y"),
      crs = result$prepared$crs, remove = FALSE), 4326)
    list(predicted = pred, observed = obs, predicted_total = nrow(grid), observed_total = nrow(observed))
  })
  output$mapNotes <- renderUI({
    req(analysisResult())
    result <- analysisResult()
    if (is.null(result$predictions)) return(helpText("Quick Preview has no prediction grid."))
    data <- mapData()
    helpText(sprintf("Point display: %s of %s predicted cells, %s of %s observed locations. Surface and downloads retain the full prediction grid.",
      nrow(data$predicted), data$predicted_total, nrow(data$observed), data$observed_total))
  })
  output$krigingMap <- renderLeaflet({
    result <- resultForPlot()
    data <- mapData()
    tab <- result$predictions
    surface <- raster::rasterFromXYZ(tab[, c("x", "y", "prediction")])
    raster::crs(surface) <- result$prepared$points@proj4string
    sd <- raster::rasterFromXYZ(tab[, c("x", "y", "sd_model")])
    raster::crs(sd) <- result$prepared$points@proj4string
    palette <- leaflet::colorNumeric("viridis", domain = tab$prediction, na.color = "transparent")
    sd_palette <- leaflet::colorNumeric("magma", domain = tab$sd_model, na.color = "transparent")
    obs_palette <- leaflet::colorNumeric("viridis", domain = result$prepared$table$value)
    pxy <- sf::st_coordinates(data$predicted)
    oxy <- sf::st_coordinates(data$observed)
    popup <- paste0("Predicted: ", signif(data$predicted$prediction, 6),
      "<br>Kriging SD (model scale): ", signif(data$predicted$sd_model, 6))
    map <- leaflet::leaflet(options = leaflet::leafletOptions(preferCanvas = TRUE)) %>%
      leaflet::addProviderTiles(leaflet::providers$OpenStreetMap, group = "Roadmap") %>%
      leaflet::addProviderTiles(leaflet::providers$Esri.WorldImagery, group = "Satellite") %>%
      leaflet::addProviderTiles(leaflet::providers$Esri.WorldTopoMap, group = "Topography") %>%
      leaflet::addProviderTiles(leaflet::providers$CartoDB.DarkMatter, group = "Night map") %>%
      leaflet::addRasterImage(surface, colors = palette, opacity = 0.7, group = "Kriging surface") %>%
      leaflet::addRasterImage(sd, colors = sd_palette, opacity = 0.7, group = "Kriging SD") %>%
      leaflet::addCircleMarkers(lng = pxy[, 1], lat = pxy[, 2], radius = 3,
        color = palette(data$predicted$prediction), fillOpacity = 0.8, stroke = FALSE,
        popup = popup, group = "Predicted point scatter") %>%
      leaflet::addCircleMarkers(lng = oxy[, 1], lat = oxy[, 2], radius = 3,
        color = obs_palette(data$observed$value), fillOpacity = 0.85, stroke = FALSE,
        popup = paste("Observed:", signif(data$observed$value, 6)), group = "Observed samples") %>%
      leaflet::addLegend(pal = palette, values = tab$prediction,
        title = htmltools::htmlEscape(result$prediction_label), group = "Kriging surface") %>%
      leaflet::addLegend(pal = palette, values = tab$prediction,
        title = "Predicted points", group = "Predicted point scatter") %>%
      leaflet::addLegend(pal = obs_palette, values = result$prepared$table$value,
        title = "Observed samples", group = "Observed samples") %>%
      leaflet::addLegend(pal = sd_palette, values = tab$sd_model,
        title = "Kriging SD (model scale)", group = "Kriging SD") %>%
      leaflet::addLayersControl(baseGroups = c("Roadmap", "Satellite", "Topography", "Night map"),
        overlayGroups = c("Kriging surface", "Predicted point scatter", "Observed samples", "Kriging SD"),
        options = leaflet::layersControlOptions(collapsed = FALSE)) %>%
      leaflet::hideGroup(c("Predicted point scatter", "Observed samples", "Kriging SD"))
    gsAddMapFullscreen(gsAddHomeButton(map))
  })

  output$voronoiPlot <- renderPlot({
    result <- resultForPlot()
    validate(need(requireNamespace("deldir", quietly = TRUE), "Install the deldir package for the Voronoi diagram."))
    validate(need(is.null(result$cfg$volume),"Voronoi diagrams use 2D coordinates. Switch to 2D for this diagram."))
    tab <- result$prepared$table
    diagram <- deldir::deldir(tab$x, tab$y, suppressMsge = TRUE)
    tiles <- deldir::tile.list(diagram)
    colours <- leaflet::colorNumeric("viridis", domain = tab$value)(tab$value)
    night <- isTRUE(input$nightMode)
    old <- graphics::par(bg = if (night) "#182632" else "white",
      fg = if (night) "#dce7ef" else "black", col.axis = if (night) "#c1d2e0" else "black",
      col.lab = if (night) "#dce7ef" else "black", col.main = if (night) "#edf4f9" else "black")
    on.exit(graphics::par(old), add = TRUE)
    plot(tiles, fillcol = colours, border = if (night) "#7892a6" else "grey70",
      main = "Voronoi diagram (source coordinates)")
  }, bg = "transparent")

  output$downloadModels <- downloadHandler(filename = function() "variogram_model_comparison.csv",
    content = function(file) utils::write.csv(resultForPlot()$comparison, file, row.names = FALSE))
  output$downloadCV <- downloadHandler(filename = function() "held_out_predictions.csv", content = function(file) {
    cv <- resultForPlot()$cv
    req(cv)
    utils::write.csv(cv, file, row.names = FALSE)
  })
  output$downloadPredictions <- downloadHandler(filename = function() "kriging_prediction_grid.csv", content = function(file) {
    result <- resultForPlot()
    req(result$predictions)
    export <- result$predictions
    export$source_crs <- result$prepared$crs$input
    export$transform <- result$cfg$transform
    export$method <- result$cfg$method
    utils::write.csv(export, file, row.names = FALSE)
  })
  output$downloadHistogram <- downloadHandler(filename = function() "measurement_histogram.png", content = function(file) {
    ggplot2::ggsave(file, plot = gsHistogram(distribution(), input$histBins, selectedLabel()),
      width = 10, height = 5, dpi = 300, bg = "white")
  })
})
