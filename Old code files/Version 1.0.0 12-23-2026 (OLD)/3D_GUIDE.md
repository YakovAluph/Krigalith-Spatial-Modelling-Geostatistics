# Krigalith Full 1.0.0  •  Working in three dimensions

**Choose 2D** for a single flat survey. **Choose 3D** for boreholes, airborne profiles or other measurements that span a volume. Each 3D estimate uses distances in all three dimensions. A single fitted model supplies every layer and cross-section.

## See the two features in the Alberta survey

1. Press **Start**, choose **3D** and click **Load 3D Alberta example**. This replaces the current input and sets the example parameters. Click **Run Analysis**.
2. In **Kriging Prediction**, drag to rotate, scroll to zoom and right-drag to pan. Increase **Show values ≥** to about **31** to separate the high values. Toggle **Ground** to see through the surface. Use **Home** to restore the view and clear the volume filters.
3. Select **Layer**. Slide to **−90 m**, then **+90 m**. The deeper anomaly and upper plume have different centres. Click a location to read the estimate, coordinates and uncertainty. Use **E–W section** and move the northing slider to cut through each feature.
4. Choose **Kriging SD** to look for poorly constrained areas. Turn on **Samples** to compare the grid with the measurement locations. Try **Full screen**, then **Exit full screen**.
5. Select **Ground surface only** under **Predict at** and run again. This evaluates the same 3D method at ground height. Export any grid you want to keep before changing an analysis setting.

The example has 168 sites near Fort McMurray, Alberta, each with 12 simulated heights from −180 to +150 m at 30 m intervals. Signal is synthetic and has no physical units. The data do not represent an actual resource, pollution event or measured plume. With the supplied 32 × 32 × 12 settings the test run produced 10,800 estimates and 1,488 masked positions. The exported table includes all 12,288 positions.

## Prepare a real survey

Use one row per observation. Choose different numeric fields for X, Y, Z and the variable to predict. For co-kriging also select a secondary measurement. Use the final XYZ position of each sample. For deviated holes, convert collar locations, along-hole distances and orientations to sample coordinates before loading the data.

| Field | Alberta example | Meaning |
| --- | --- | --- |
| X | Longitude | Longitude for WGS84, easting for a projected survey |
| Y | Latitude | Latitude for WGS84, northing for a projected survey |
| Measurement | Signal | Quantity to estimate |
| Z | Height_m | Signed height in metres relative to the local ground |
| Ground | Ground_m | Surveyed elevation in metres above mean sea level (MSL) |
| Alternative Z | Elevation_m | Absolute elevation in the same vertical datum |

Choose the horizontal coordinate system that matches the file. For UTM, check the zone and hemisphere. The working coordinates are metric. Projected surveys in metres retain their projection. Geographic and other non-metric data use a local azimuthal equidistant projection centred on the study area. Use a single local survey that does not cross the date line.

Use at least ten complete, distinct XYZ locations spread across an area and a range of elevations. A flat plane or a single vertical trace cannot constrain a volume. Rows missing a required numeric value are dropped. The engine averages measurements at identical XYZ positions. It keeps different depths at the same XY location separate. Supply one consistent ground elevation per site.

## Choose what Z measures

For a site with ground elevation 310 m MSL, a sample at 280 m MSL can be entered in any one of these ways.

| What does Z measure? | Z in metres | Calculation |
| --- | ---: | --- |
| Signed height from ground (+ up) | −30 | 310 + (−30) = 280 |
| Depth below ground (+ down) | 30 | 310 − 30 = 280 |
| Elevation above mean sea level | 280 | Use Z directly |

The Z column may use metres or international feet. All ground values, target heights and output heights use metres. Match the vertical datum across files. Krigalith does not convert ellipsoidal GPS heights into MSL elevations.

| Ground reference | When to use it |
| --- | --- |
| Local zero | You only know relative heights or depths. Ground is a common flat zero. MSL fields stay empty. |
| Sea level only | You know absolute elevations but the terrain is unknown. Choose MSL Z and full range or custom MSL levels. Ground and relative heights stay empty. |
| Survey column | You have ground elevation at each XY site. Between sites, ground uses inverse squared distance to up to eight nearby sites. |
| Ground GeoTIFF | You have a georeferenced elevation raster. The first band must be in metres and cover the survey and prediction area. Ground is sampled bilinearly. |
| Known flat elevation | The surface can be represented by one known MSL height. |

**Full sampled range** follows the Z reference. Depth and height inputs give ground-relative layers. MSL inputs give constant-elevation layers. **Underground to ground** includes the negative extent and zero. **Ground to atmosphere** includes zero and the positive extent. Custom limits can straddle the ground. The atmosphere option predicts a static spatial field and does not simulate wind or motion over time.

## Fit and inspect the model

- Start at 32 × 32 with 12 levels. Double both horizontal dimensions and the work per level roughly quadruples. **Quick Preview** skips the prediction grid. **Stop** cancels a running job and keeps the input and settings.
- **Vertical distance multiplier** affects the variogram, neighbourhoods and estimates. At 3, one vertical metre has the distance weight of three horizontal metres. Start at 1 if the scales are comparable. Compare plausible values with held-out sites. **View Z** only stretches the picture.
- **Hold out entire X/Y sites** keeps all depths of a held-out borehole out of its training fold. Use enough sites for the chosen number of folds. Random sample splits can give optimistic results when nearby depths of the same hole remain in training.
- Review the variogram fit, held-out error and validation coverage before relying on a map. The automatic comparison includes spherical, exponential, Gaussian, Matérn, Stein and a nugget baseline. A selected pure nugget indicates no fitted continuity. A smooth image alone cannot establish accuracy.
- These are point estimates. A volume of coloured nodes does not give a block average, tonnage or reserve estimate. Survey ground interpolation contributes additional uncertainty that is absent from the kriging SD. Check for sparse vertical support, faults and boundaries between materials. A single model can interpolate across those boundaries.
- If WebGL 2 is unavailable, the viewer offers flat plan layers and vertical sections. The same numerical predictions and download remain available.

## Read the XYZ download

**Download full XYZ grid** saves a CSV. Filter to rows with `in_mask = TRUE` and finite `prediction` for analysis. A blank estimate inside the mask indicates a failed or unsupported prediction. The mask is horizontal. The `outside_sample_z` flag checks the overall observed elevation range, so it can miss local extrapolation between holes.

| CSV columns | Meaning |
| --- | --- |
| x, y, xy_crs | Working horizontal coordinates and their projection |
| longitude, latitude | WGS84 coordinates |
| layer, level_m, level_reference | Layer index, level in metres and reference |
| ground_m, height_m, z_msl_m | Ground elevation, signed height above ground and absolute elevation where known |
| model_prediction, variance, sd_model | Estimate and uncertainty on the model scale |
| prediction | Displayed estimate. With log1p this is a back-transformed median. Indicator output represents exceedance probability. |
| model, method, transform, vertical_multiplier, ground_source | Analysis settings |

## Optional Google Maps check

Open **Google Maps · Check a surface elevation**, select **Open Google view**, enter your own restricted key and click **Connect**. The Google project needs Maps JavaScript API, Elevation API and billing. Charges may apply. Local browser origin restrictions can prevent authorization. Leave the panel closed if the survey location is sensitive or the key is unavailable.

**Layer** shows the selected horizontal grid. **Volume** shows its lowest visible level. Vertical sections keep the last selected horizontal layer. Click the Google map to request one surface reading. It is displayed only in that panel. The terrain used for modelling comes from your chosen ground reference. Google Maps Platform terms restrict building terrain models from Elevation API readings.

The embedded map receives grid locations and colours. Google receives map requests and clicked coordinates. Closing the panel clears its view. No key is bundled. The local kriging engine works without the Google panel. The separate 2D basemap also needs a network connection to display online imagery.

[Google elevation service](https://developers.google.com/maps/documentation/javascript/elevation) · [Billing](https://developers.google.com/maps/documentation/javascript/usage-and-billing) · [Platform terms](https://cloud.google.com/maps-platform/terms) · [Google privacy](https://policies.google.com/privacy)
