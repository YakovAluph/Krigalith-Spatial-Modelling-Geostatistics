# Krigalith Full 1.0.1

**Spatial Modelling & Geostatistics** · Windows x64 · Lead developer Yakov Aluph · Supervisor Ashok Krishnamurthy

This is the editable desktop project. Use the separate Windows ZIP for installation. The hosted 2D edition remains separate. Keep its deployment folder unchanged. This project contains the Full edition with 2D as the default and 3D available from the Interpolation control.

See [START_HERE.txt](START_HERE.txt) for the first launch and [3D_GUIDE.md](3D_GUIDE.md) for the survey workflow, vertical references, Google view and scientific limits. [BUILD_VALIDATION.json](BUILD_VALIDATION.json) records the checks and exact installer digest.

## New in 1.0.1

- **File → Return to Main Menu** (Ctrl+Shift+M) returns to the globe. **Resume** or Enter reopens the same workspace. A running analysis continues. Use **Stop analysis** in the workspace to cancel, or **Exit Krigalith** to close the application.
- **View → System Monitor** shows or hides a slim status bar. It samples the whole computer once per second while the workspace is visible. It pauses at the main menu and when minimized. Wider windows also show used and total physical memory in GiB.
- RAM comes from physical memory in use. CPU comes from changes in idle and total time across logical processors. GPU estimates the busiest engine across adapters by combining process readings on each engine. A dash means a baseline is pending or the counter is unavailable. The monitor needs no network access. It never changes grid resolution or blocks a job.

## Rebuild on Windows x64

Install Node.js 24 or later on the development computer. Extract this project and open PowerShell in the directory containing package.json.

1. Run `npm ci` to install the pinned development tools.
2. For a reproducible runtime, copy the installed Krigalith folder's `resources/runtime/R` directory to `runtime/R` in this project. Check that `runtime/R/bin/x64/Rscript.exe` exists. If you are starting without an installed copy, the next command can fetch the runtime while the pinned downloads remain available.
3. Run `npm run prepare:runtime`. This reuses matching R and package versions or downloads Windows binaries and checks their recorded SHA-256 values. Keep a copy of the runtime because CRAN may rotate old binary URLs.
4. Run `npm test` and the R tests below. Use `npm start` to try the app during development.
5. Run `npm run build:windows`. The installer is written to `dist`. The build is unsigned, uses English installer text and does not publish anything. End users get the runtime in Setup. They do not need this development environment.

The project omits generated directories, downloaded runtimes, dependency caches and previous builds. For a version change update package.json and the lock file together. The build script synchronizes version labels. For new R dependencies, update the runtime manifest with the Windows binaries, source URLs, licences and checksums and repeat the tests. On Linux the helper temporarily uses the pinned builder's JavaScript uninstaller reader and restores its files afterwards. The Windows build path uses the native builder.

### Optional rebuild of the GPU helper

The project includes the x64 reader in `build/krigalith-gpu.exe`. Only rebuild it when modifying the native code. From the project root with Zig 0.14.1 installed, run the following command.

```powershell
zig cc -target x86_64-windows-gnu -Os -s -Wall native/gpu.c -lpdh -o build/krigalith-gpu.exe
```

To check aggregation, compile and run `native/test-engine.c` with a C compiler on the test host. The reader queries [Windows performance counters](https://learn.microsoft.com/en-us/windows/win32/api/pdh/nf-pdh-pdhgetformattedcounterarrayw) through PDH. Driver support varies. The **View** toggle stops the reader and starts a fresh one when re-enabled.

## Run the tests against the actual Windows runtime

From the project root in PowerShell after preparing the runtime, run the following commands. They use the same library as the desktop build.

```powershell
Push-Location app
try {
  & ..\runtime\R\bin\x64\Rscript.exe --vanilla tests\run_checks.R
  if ($LASTEXITCODE -ne 0) { throw 'Core checks failed' }
} finally {
  Pop-Location
}
```

The optional large-grid test is memory intensive because it deliberately makes a second, unbatched prediction for comparison. From the app directory run `..\runtime\R\bin\x64\Rscript.exe --vanilla tests\test_large_volume.R`. Expect 389,951 predictions and 20,049 masked rows. A deliberately invalid EPSG in the core test can produce a warning.

For a native installation check, close the old version, install the new Setup and follow START_HERE.txt. Also try one 2D file with known results, check the 3D demo counts, stop and restart a job, switch back to 2D, export a CSV and reopen the application. The live Google integration needs a key and network access. Check that the key restrictions are compatible with the local origin before making this feature available to others.

## What to edit

| Component | Files |
| --- | --- |
| Desktop window, lifecycle and local R launch | desktop/main.cjs, desktop/runtime.cjs, desktop/bootstrap.R |
| File and View commands, lifecycle and status bar | desktop/controls.cjs, desktop/main.cjs, desktop/preload.cjs |
| Host resource sampling | desktop/resources.cjs, native/gpu.c, native/gpu-engine.h |
| Welcome and resume behaviour | app/title_screen_source/intro.js, intro.html, intro.css. Run `python app/title_screen_source/rebuild.py` after edits. |
| Icon and loading screen | build/icon.ico, build/icon.png, build/icon.svg, desktop/logo.svg, desktop/loading.html |
| Version and installer packaging | package.json, package-lock.json, scripts/, runtime-manifest.json |
| Import, 2D and shared statistics | app/global.R, app/ui.R, app/server.R |
| XYZ geometry, terrain, levels, masks and batched prediction | app/volume/engine.R |
| 3D settings, viewer payload and export | app/volume/panel.R |
| Shiny binding, viewer, Three.js scene and fallback | app/www/volume.js, explorer.js, scene.js, volume.css |
| Optional Google surface check | app/www/ground.html, app/www/ground.js |
| Synthetic survey and generator | app/examples/ |
| Regression checks | app/tests/, app/check_*.R, desktop/tests/ |

## Engineering notes

The R process listens on loopback. Each analysis runs in a cancellable worker. Prediction uses local neighbourhoods at up to 2,048 target locations per call. The full grid still occupies memory in R and in the viewer. The default site split keeps an entire XY position together across depths. The viewer receives the completed grid, so moving the camera, filtering and slicing require no model refit.

The app removes temporary session directories on normal shutdown and checks for stale session directories on startup. The local display preference, diagnostic log and deliberately exported files can remain. Use **Help → Open startup log** to diagnose errors. Review logs for sensitive information before sharing. Basemaps and user-initiated Google checks contact online services.

The Windows installer was built on Linux with NSIS 3.11 using a workspace-local temporary directory. The application, installer payload and metadata were inspected after extraction. Numerical and desktop interaction tests used Linux R and Electron. Native Windows launch, GPU counter readings, installation, upgrade and removal have yet to be exercised for this release. No live API key was used.

## Design references

- [Carleton University, R Studio’s Spatial Capabilities going 3D!](https://dges.carleton.ca/CUOSGwiki/index.php/R_Studio%E2%80%99s_Spatial_Capabilities_going_3D%21) informed the interactive surface and sample views.
- [Joe Sadow, Spatial Interpolation](https://www.joesadow.com/interestingmath/2018/6/9/spatial-interpolation-kriging-and-radial-basis-functions) informed the borehole workflow and independent check of the ordinary kriging weights.
- [Spatio-Temporal Kriging in R](https://www.r-bloggers.com/2015/08/spatio-temporal-kriging-in-r/) informed how one model can be explored in slices. Here the third axis is spatial height in metres. There is no time covariance parameter.
- [Spatial Interpolation Using Machine Learning, Natural Resources Research](https://link.springer.com/article/10.1007/s11053-023-10280-7) provided context for synthetic validation and the distinction between point estimates and block models. This release uses geostatistical point predictions.
- [gstat kriging documentation](https://r-spatial.github.io/gstat/reference/krige.html) describes the interpolation engine.

## Third-party components

R and its packages retain their installed licences and DESCRIPTION metadata. The runtime manifest records pinned package versions and source URLs. Electron includes its licence and Chromium notices. The supplied Earth textures, typography and Three.js notices are in app/LICENSES. The 3D explorer bundles Three.js 0.180.0 with a local import path in OrbitControls. Keep the notices with redistributed copies. Before a public release, review the distribution obligations of bundled components and [Google's elevation policies](https://developers.google.com/maps/documentation/elevation/policies) for public terms and privacy notices.
