<img width="100" height="100" alt="Krigalith logo" src="https://github.com/user-attachments/assets/27744df4-c95d-415f-80af-63965bd8bb33" />

# Krigalith

**Spatial Modelling & Geostatistics**

[Open the 2D web app](https://yakovaluph.shinyapps.io/krigalith/) · [Download Desktop 1.0 for Windows](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/releases/tag/Krigalith_Version_1.0) · [Browse sample data](./www_Sample%20Data/) · [Read the 3D guide](./Krigalith%20Desktop%20Version%20%28Update%201.0%29/3D_GUIDE.md)

## 📌 Project Description

Krigalith helps researchers, ,meteorologists, geoscientists and students estimate values between sampling locations and assess how uncertain those estimates are. Atmospheric gas concentrations, map soil moisture across a region, compare predictions with field measurements or follow a geophysical anomaly through a series of borehole cross-sections.

## 🖥️ Choose an Edition

| Feature | Shiny Edition 0.9.8.11 | Desktop Full 1.0.0 |
| --- | --- | --- |
| Platform | Web browser | Windows x64 |
| Processing | Hosted on [shinyapps.io](https://www.shinyapps.io/) | Local computer |
| 2D kriging and interactive maps | Yes | Yes |
| Variogram comparison and cross-validation | Yes | Yes |
| 3D kriging, terrain and cross-sections | — | Yes |
| Offline analysis | — | Yes |

The Windows installer includes R and the required packages. You can run Krigalith without installing RStudio. The installer is unsigned, so Windows may display an unknown-publisher notice.

Desktop calculations work offline. Online basemaps request imagery for the area in view. For sensitive survey locations, use Desktop offline.

## 💻 Try Krigalith

### 2D · Map soil moisture in Hawaii

1. Download [Hawaii_Soil_Moisture.csv](https://raw.githubusercontent.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/main/www_Sample%20Data/2D%20Sample%20Data/Hawaii_Soil_Moisture.csv) and upload it in either edition.
2. Choose **Longitude/Latitude**. Set **X** to `Longitude`, **Y** to `Latitude` and **Measurement** to `Soil_Moisture`. Latitude appears first in this file.
3. Select **Ordinary Kriging** and **Compare models automatically**. Under **Model fitting and validation settings**, keep **Run cross-validation** checked.
4. Click **Run Analysis**. Open **Cross-validation** to compare predictions with measurements withheld from the model.
5. In **Kriging Prediction**, compare the **Kriging surface** and **Kriging SD** layers to see where estimates are less certain.

### 3D · Explore a buried anomaly and an elevated plume

1. Open Desktop, press **Start**, select **3D** and click **Load 3D Alberta example**.
2. Click **Run Analysis**. In **Kriging Prediction**, rotate the volume and raise **Show values ≥** to about **31**.
3. Choose **Layer** and compare **−90 m** with **+90 m**. Switch to **E–W section** and move the slider to locate each feature.
4. Click a grid point to inspect its coordinates, estimate and uncertainty. Select **Download full XYZ grid** to save all levels.

The [simulated Alberta survey](./Krigalith%20Desktop%20Version%20%28Update%201.0%29/App%20files/examples/Krigalith_3D_Alberta.csv) contains **2,016 measurements at 168 sites**. Each site has 12 samples from 180 m below ground to 150 m above it. Both features are synthetic.

## 🗺️ Supported Data and Coordinates

Use one row per observation and a numeric measurement that varies across the survey. Model fitting requires at least **10 distinct valid sample locations**.

| Analysis | Required fields |
| --- | --- |
| 2D kriging | X, Y and measurement |
| 3D kriging | X, Y, Z and measurement |
| 3D with surveyed ground | Add ground elevation in metres above mean sea level |
| Co-kriging | Add a secondary measurement at the same locations |

Krigalith averages repeated measurements at identical XY positions in 2D and identical XYZ positions in 3D. Different depths at the same borehole remain distinct in 3D. A 3D survey must span a volume. A single flat layer or one vertical borehole is insufficient.

### File Formats

| Input | Supported content |
| --- | --- |
| `.csv`, `.txt` | Delimited tables |
| `.xls`, `.xlsx` | Excel worksheets with column headings |
| `.asc`, `.ascii` | ASCII grids or delimited tables |
| `.tif`, `.tiff` | Raster data, including GeoTIFF |
| `.geojson`, `.json` | GeoJSON Point features with simple measurement properties |
| `.xml` | Repeated flat `<row>`, `<record>` or `<point>` elements |

Both editions set a 30 MiB upload request limit. The main raster reader accepts up to five million cell values across all bands.

### Horizontal and Vertical Coordinates

- **X and Y** represent longitude and latitude or easting and northing. Choose the coordinate reference system (CRS) recorded with your survey.
- **Projections** include WGS84 UTM zones 1–60 in both hemispheres, selected NAD83 and ETRS89 zones, Irish Transverse Mercator (EPSG:2157) and custom EPSG codes.
- **Z** can represent signed height from ground, positive depth below ground or elevation above mean sea level. Z accepts metres or international feet.
- **Ground references** include local zero, a known flat elevation, surveyed ground elevations or a ground GeoTIFF. Use **Sea level only** when terrain is unknown.

For example, at a site 310 m above sea level, a sample 30 m underground has a signed height of **−30 m**, a depth of **+30 m** and an elevation of **280 m**.

## 📊 Analysis and Visualization

- **Kriging methods** — Ordinary, simple, universal, indicator and co-kriging.
- **Variogram models** — Spherical, exponential, Gaussian, Matérn, Stein Matérn and a nugget-only baseline.
- **Model selection** — Choose manually or compare models by cross-validation root mean squared error (RMSE) or weighted variogram fit error.
- **Data exploration** — Histograms, density plots, count plots, spatial scatter and 2D Voronoi diagrams.
- **Validation** — Compare mean error, mean absolute error, RMSE and coverage. Inspect observed versus predicted values, residual maps and Q–Q plots.
- **2D maps** — Toggle observed samples, predicted points, surfaces and uncertainty. Use **Home** to return to the survey area or expand the map to full screen.
- **Run controls** — Adjust grid resolution, neighbourhood size and prediction boundaries. **Quick Preview** skips the grid. **Stop analysis** keeps your upload and settings.

### Desktop 3D Modelling

Krigalith uses distances in all three dimensions to predict underground, at the surface or above ground. Explore the volume through horizontal layers and east–west or north–south sections.

- **Vertical distance multiplier** changes the model. **View Z** changes only the display.
- **Hold out entire X/Y sites** keeps all depths of a borehole together during validation, helping assess predictions at unsampled sites.
- **Google Maps** offers an optional online surface elevation check using your own API key. Google readings stay outside the model and downloads.
- **WebGL 2** enables the rotating volume. Flat layer and section views remain available without it.

### Downloadable Results

| Format | Output |
| --- | --- |
| CSV | Model comparison, held-out predictions and 2D prediction grid |
| CSV · Desktop 3D | Full XYZ grid with elevations, predictions, uncertainty and mask flags |
| PNG | Measurement histogram |

**Interpreting results.** Grid values are point estimates. A coloured volume alone cannot establish tonnage or mineral reserves. Kriging SD describes uncertainty under the fitted model. When using a log transformation, SD stays on the log scale.

## 📷 Software Screenshots

**3D rendered prediction of gold deposists with drill hole data publicized from the Thalanga Australian Gold mine.**
<img width="3000" height="2000" alt="image" src="https://github.com/user-attachments/assets/8f4fc532-c339-4b26-a5d4-7ff4311c80e2" />

**2D kriging predictions of Crete ground water data sourced from Professor Ashok Krishnamurthy.**
<img width="1261" height="764" alt="2D kriging surface with observed samples and map controls" src="https://github.com/user-attachments/assets/f5029c14-8cd0-4627-911d-e0540a9ae925" />

<details>
<summary>View cross-validation, night mode and the earlier title screen</summary>

<img width="1271" height="941" alt="Observed versus predicted values and residual Q–Q plot" src="https://github.com/user-attachments/assets/6440449e-2df2-4218-a407-f9d0975905fb" />

<img width="1905" height="943" alt="Upload and modelling controls in night mode" src="https://github.com/user-attachments/assets/53c89301-b8df-4609-8e31-6c65dbacb6fc" />

<img width="1920" height="942" alt="Earlier Krigalith title screen showing Earth" src="https://github.com/user-attachments/assets/5dc0914b-6142-474e-bd67-ce29da6bcca3" />

</details>

## 🗃️ Project Files

[Desktop source code · 1.0](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/tree/main/Krigalith%20Desktop%20Version%20(Update%201.0)) · [Shiny source code · 0.9.8.11](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/tree/main/Krigalith%20Shinyio%20Version%20(Update%200.9.8.11))

| File or folder | Purpose |
| --- | --- |
| `README.md` | Project overview and usage guide |
| `global.R` | File readers, projections and statistical functions |
| `ui.R` | Shiny interface and analysis controls |
| `server.R` | Analysis jobs, plots, maps and downloads |
| `App files/volume/` | Desktop 3D engine, terrain handling and XYZ export |
| `App files/www/` | Interactive 3D viewer and Google Maps panel |
| `desktop/` | Electron launcher and local R startup |
| `package.json` and `runtime-manifest.json` | Desktop build settings and bundled dependencies |
| `tests/` | Automated checks within each application |
| `www_Sample Data/` | 2D and 3D datasets |

**Building Desktop from source.** In your local copy of the Desktop folder, rename its nested `App files` directory to `app` before following the [build instructions](./Krigalith%20Desktop%20Version%20%28Update%201.0%29/README.md). The launcher and build scripts expect that name. This step only applies to source builds.

## 🚀 Technologies Used

| Purpose | Technologies |
| --- | --- |
| Application and interface | [R](https://www.r-project.org/), [Shiny](https://shiny.posit.co/), shinyjs, shinythemes, DT |
| Geostatistics | [gstat](https://cran.r-project.org/web/packages/gstat/), sp |
| Spatial data and terrain | sf, terra, raster, FNN, deldir |
| File import and processing | data.table, readxl, xml2 |
| Maps and plots | [leaflet](https://rstudio.github.io/leaflet/), [ggplot2](https://ggplot2.tidyverse.org/), htmlwidgets |
| 3D visualization | JavaScript, Three.js, WebGL 2, HTML Canvas |
| Background calculations | callr |
| Desktop packaging | Electron, Node.js, electron-builder, NSIS |

## 📚 Scientific References and Further Reading

### Statistical Methods

- [Pebesma (2004) — Multivariable geostatistics in S: the gstat package](https://doi.org/10.1016/j.cageo.2004.03.012)
- [gstat documentation — Kriging](https://r-spatial.github.io/gstat/reference/krige.html) and [experimental variograms](https://r-spatial.github.io/gstat/reference/variogram.html)

### 3D Visualization and Related Research

- [Carleton University — R Studio’s Spatial Capabilities going 3D!](https://dges.carleton.ca/CUOSGwiki/index.php/R_Studio%E2%80%99s_Spatial_Capabilities_going_3D!)
- [Sadow (2018) — Spatial Interpolation: An Introduction to Kriging](https://www.joesadow.com/interestingmath/2018/6/9/spatial-interpolation-kriging-and-radial-basis-functions)
- [Yang & Jia (2024) — 3D spatial interpolation of soil heavy metals by combining kriging with depth function trend model](https://doi.org/10.1016/j.jhazmat.2023.132571)
- [Veronesi (2015) — Spatio-Temporal Kriging in R](https://www.r-bloggers.com/2015/08/spatio-temporal-kriging-in-r/)
- [Nwaila et al. (2024) — Spatial Interpolation Using Machine Learning: From Patterns and Regularities to Block Models](https://link.springer.com/article/10.1007/s11053-023-10280-7)

The last two articles explore time-dependent interpolation and machine-learning block models. Krigalith 1.0 uses spatial elevation as its third coordinate and performs geostatistical point prediction.

## 🔗 Author Information

- **[Yakov Aluph](https://github.com/YakovAluph)** — Founder and Senior Developer
- **[Professor Ashok Krishnamurthy](https://github.com/ashokkrish)** — Supervisor
- **[Jacie-B](https://github.com/jacie-b)** — Assistant Code Organizer
- **[Anna-C](https://github.com/AnnaChmurzynskii)** — Geophysics Data Analysis Tester

## 🐛 Reporting Issues

[Open a GitHub issue](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/issues) with your edition, version, operating system or browser, selected coordinates, analysis settings and steps to reproduce the problem. Use a small synthetic example and leave out confidential survey data, API keys and deployment credentials.

[![YakovAluph's GitHubCard](https://githubcard.com/YakovAluph.svg?d=hM-9PPnE1JpS)](https://githubcard.com/YakovAluph/card?utm_source=github&utm_medium=readme)
