# Krigalith 0.9.8 title screen

## Install

1. Extract the ZIP. Copy **global.R**, **server.R** and **ui.R** into your app
   directory, replacing the three corresponding files together.
2. Restart the app. For example, run `shiny::runApp("/path/to/your/app")`.
3. Click **Start** or press **Enter** to open the existing analysis workspace.

The title screen itself needs no new R packages. The controls update uses
**callr** for cancellable analysis; install it once with `install.packages("callr")`.
The font, day/night Earth textures, style and animation are embedded in ui.R.
There is no additional www/ or R/ directory
to deploy. Your three-file deployment selection remains sufficient:

```r
rsconnect::deployApp(
  appDir = "/path/to/your/app",
  appFiles = c("global.R", "server.R", "ui.R"),
  account = "yakovaluph"
)
```

Use the folder containing the extracted R files for appDir. Account setup is
separate; do not put account tokens or secrets into these files.

## Included behavior

- Krigalith title in locally embedded Space Grotesk, with the italic subtitle
  “Spatial Modelling & Geostatistics”.
- Top-left `version 0.9.8`, with Yakov Aluph and Ashok Krishnamurthy credited
  at the top right. The main workspace repeats the build/credits beside the
  new header and Night-mode switch.
- Star field, a partly visible Earth, a blue atmospheric rim, and day/night
  lighting. The texture turns once in approximately four minutes.
- Responsive desktop, portrait phone and short landscape layouts.
- Start and Enter reveal the existing workspace, notify Shiny that it is
  visible, and move keyboard focus to the workspace heading.
- A still Earth when the browser requests reduced motion; a CSS Earth view
  when WebGL is unavailable. Start and Enter work in both cases.
- Animation pauses in a hidden tab and stops when the workspace opens. The
  decorative WebGL context is then released.
- A small centered notice at the bottom explains local versus hosted
  computation, temporary session storage, downloaded files and external basemaps.

The title screen appears on each fresh page load. It is an introduction,
not an authentication or access-control feature. Reset Values retains its
existing behavior inside the analysis workspace.

## Where the additions are

| File | Change |
| --- | --- |
| ui.R | Existing fluidPage stored as krigalith_workspace; introductory HTML/CSS/JavaScript before a hidden workspace wrapper |
| server.R | Intro event plus the cancellable-job, upload and reset logic described in CONTROLS_UPDATE.md |
| global.R | Existing engine plus worker/full-screen map helpers and upload compatibility fixes |
| title_screen_source/ | Readable reference and editable title-screen components; not needed at runtime |
| LICENSES/ | Font license and Earth texture source/credit information |

The existing upload controls, projections, model selection, analysis engine,
plots, downloads and map behavior are retained. The workspace now uses the
Krigalith heading/logo and the build, credits and Night-mode control described
in APPEARANCE_UPDATE.md.

## Optional title-screen edits

Edit `title_screen_source/intro.html` to change the visible title, subtitle,
version or credits. Edit `intro.css` for appearance and `intro.js` for the
animation and transition. The `__FONT_*__` and `__EARTH_*__` placeholders are
intentional; the maintenance helper reuses the assets embedded in ui.R.

After edits, run the following from the extracted app directory, then restart:

```sh
python3 title_screen_source/rebuild.py
```

Python 3 is needed only for this optional editing helper. The app and its
three-file deployment do not load the helper or the source directory.

The separate `Krigalith_0_9_8_Appearance_Preview.html` is a standalone browser preview.
After Start/Enter it shows the main header, Night-mode switch and a preview
explanation. It does not contain the Shiny analysis application. In the R
app, the same action opens the real workspace instead.

## Verification

Headless Chromium checks passed for the desktop and phone layouts, font
loading, the requested labels, animated WebGL rendering, Start, Enter,
keyboard focus, reduced motion, the CSS fallback, and a deferred Shiny
connection handoff. The preview produced no JavaScript errors or external
network requests. Browser screenshots were visually inspected.

The updated disclaimer was checked for visibility without overlap in portrait
phone and short landscape viewports, and in the live desktop Shiny app. R
parsing, numerical/reader/plot checks and live Shiny controls have now been run;
see CONTROLS_UPDATE.md for current validation details. Optional source rebuild
helpers reproduce the bundled R files. After copying the files, launch locally
and run a normal upload/analysis before deploying on your chosen platform.
