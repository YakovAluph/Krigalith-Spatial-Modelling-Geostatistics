# Embedded asset credits

The Earth background is rendered at runtime with a custom WebGL shader and
uses the following day and night texture files from the official three.js
planetary examples:

- Day/clouds: https://threejs.org/examples/textures/planets/earth_atmos_2048.jpg
- Night/city lights: https://threejs.org/examples/textures/planets/earth_lights_2048.png
- Upstream example: https://threejs.org/examples/webgl_shaders_earth.html
- Source project: https://github.com/mrdoob/three.js

Earth imagery credit: NASA. For NASA imagery and usage guidance see:
https://www.nasa.gov/nasa-brand-center/images-and-media/

The upstream three.js MIT notice is included as THREE_MIT.txt. The app does
not load the three.js library; it uses the browser's native WebGL API.

Space Grotesk by Florian Karsten is embedded under the SIL Open Font License
1.1. Its complete notice and license are included in Space_Grotesk_OFL.txt.
Font source: https://github.com/floriankarsten/space-grotesk

The user's uploaded reference image informed the composition. It is not
redistributed in this release or used as an embedded texture.
