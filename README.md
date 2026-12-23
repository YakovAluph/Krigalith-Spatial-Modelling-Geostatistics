<img width="100" height="100" alt="icon" src="https://github.com/user-attachments/assets/27744df4-c95d-415f-80af-63965bd8bb33" />

## Krigalith
Spatial Modelling & Geostatistics software

## 📌 Project Description

This interactive Shiny web application allows users to upload geospatial datasets, explore and visualize **variograms**, perform **ordinary kriging**, and generate **interactive spatial maps** using `leaflet`. It is designed to assist researchers, geoscientists, and students in understanding spatial interpolation and geostatistics through an easy-to-use visual platform.

The app supports:
- Multiple variogram models (Spherical, Exponential, Gaussian, Matern)
- Real-time interactive mapping with leaflet
- Cross-validation with downloadable results (ITS BACK in file version 0.9.7!)
- Automatic jittering of duplicate coordinates
- Geospatial coordinate support (Latitude/Longitude or Easting/Northing)
- Kriging raster visualizations
- 3D spatial Kirging rendering and Pedictions
- Downloadable outputs (CSV, PNG, GeoTIFF)
- Deployable via [ShinyApps.io](https://www.shinyapps.io/) or locally on R Studio (recommended option for optimal RAM usage).
- ShinyApp io link: (https://yakovaluph.shinyapps.io/krigalith/)
- Installable Software Version **[1.0](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/releases/tag/Krigalith_Version_1.0)**

## 🔗 Author Information

- **[Yakov Aluph](https://github.com/YakovAluph)** – *Founder - Senior Developer*  
- **[Professor Ashok Krishnamurthy](https://github.com/ashokkrish)** – *Supervisor*
- **[Jacie-B](https://github.com/jacie-b)** - *Assistant Code Organizer*
- **[Anna-C](https://github.com/AnnaChmurzynskii)** - *Geophysics data anaylsis tester*

## 💻 How to Use

1. Upload a `.csv`, `.txt`, `xls`, or a `xlsx` file with at least three columns: X, Y, and a value column (e.g., groundwater level).
2. Choose the coordinate type (Lat/Lon or Easting/Northing).
3. Select the variogram model.
4. Click "Run Analysis" to view plots and maps.
5. Use "Run Cross-Validation" for accuracy check.
6. Download results via buttons on the main panel.

Software Screenshots:

<img width="1920" height="942" alt="image" src="https://github.com/user-attachments/assets/5dc0914b-6142-474e-bd67-ce29da6bcca3" />

<img width="1905" height="943" alt="image" src="https://github.com/user-attachments/assets/53c89301-b8df-4609-8e31-6c65dbacb6fc" />

<img width="1271" height="941" alt="image" src="https://github.com/user-attachments/assets/6440449e-2df2-4218-a407-f9d0975905fb" />

<img width="1261" height="764" alt="image" src="https://github.com/user-attachments/assets/f5029c14-8cd0-4627-911d-e0540a9ae925" />

## 🗃️ Files
- `README.md` – Project description and usage guide.

## 🗃️ Current Desktop R-Code App version **[1.0](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/tree/main/Krigalith%20Desktop%20Version%20(Update%201.0))**

## 🗃️ Current Shinyio App version **[0.9.8.11 Shiny Edition](https://github.com/YakovAluph/Krigalith-Spatial-Modelling-Geostatistics/tree/main/Krigalith%20Shinyio%20Version%20(Update%200.9.8.11))**
- `global.R` – Global variables and setup.
- `ui.R` – UI layout using `shiny`.
- `server.R` – Server logic: data wrangling, modeling, visualization.

## 🚀 Technologies Used

- [R](https://www.r-project.org/)
- [Shiny](https://shiny.posit.co/)
- [gstat](https://cran.r-project.org/web/packages/gstat/)
- [leaflet](https://rstudio.github.io/leaflet/)
- [ggplot2](https://ggplot2.tidyverse.org/)
