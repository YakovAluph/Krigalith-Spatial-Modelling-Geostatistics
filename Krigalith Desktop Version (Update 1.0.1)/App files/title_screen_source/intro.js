(function () {
  'use strict';
  const dayTextureURL = '__EARTH_DAY__';
  const nightTextureURL = '__EARTH_NIGHT__';
  function init() {
    const intro = document.getElementById('krigalith-intro');
    const app = document.getElementById('krigalith-app');
    const startButton = document.getElementById('krigalith-start');
    let canvas = document.getElementById('krigalith-earth');
    if (!intro || !app || !startButton || intro.dataset.initialized) return;
    intro.dataset.initialized = 'true';
    let entered = false;
    let leavingTimer = 0, savedScroll = 0, lastFocus = null;
    const hint = intro.querySelector('.krigalith-key-hint');
    const startLabel = startButton.querySelector('span');
    async function returnToMenu() {
      if (!entered) return;
      if (document.fullscreenElement) {
        try { await document.exitFullscreen(); } catch { return; }
      }
      if (!entered) return;
      document.querySelector('.krigalith-map-expanded .krigalith-fullscreen-button')?.click();
      entered = false;
      clearTimeout(leavingTimer);
      pendingShinyStart = false;
      savedScroll = window.scrollY;
      lastFocus = document.activeElement;
      app.inert = true;
      // Keep the mounted workspace and its job alive, including Shiny bindings.
      document.body.classList.add('krigalith-intro-open');
      intro.classList.remove('globe-ready','globe-fallback','is-leaving');
      intro.removeAttribute('aria-hidden');
      intro.hidden = false;
      intro.style.display = '';
      startLabel.textContent = 'Resume';
      startButton.setAttribute('aria-label','Resume Krigalith workspace');
      startButton.focus({preventScroll:true});
      app.setAttribute('aria-hidden','true');
      // Each intro visit owns a fresh canvas. Delayed GPU cleanup from the
      // last visit cannot lose the new WebGL context.
      const nextCanvas = canvas.cloneNode(false);
      canvas.replaceWith(nextCanvas);
      canvas = nextCanvas;
      stopGlobe = function () {};
      launchGlobe();
      document.dispatchEvent(new CustomEvent('krigalith:menu'));
    }
    document.addEventListener('krigalith:return', returnToMenu);
    const progressBox = document.getElementById('analysisProgress');
    function refreshHint() {
      if (entered || startLabel.textContent !== 'Resume' || !hint) return;
      const running = progressBox && getComputedStyle(progressBox).display !== 'none' &&
        !progressBox.classList.contains('shinyjs-hide');
      hint.textContent = running ? 'Analysis in progress · Press Enter to resume' : 'Your workspace is open · Press Enter to resume';
    }
    document.addEventListener('krigalith:menu',refreshHint);
    if (progressBox) new MutationObserver(refreshHint).observe(progressBox,{attributes:true,attributeFilter:['class','style']});
    let pendingShinyStart = false;
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    let stopGlobe = function () {};
    document.title = 'Krigalith | Spatial Modelling & Geostatistics';
    document.body.classList.add('krigalith-intro-open');
    app.inert = true;

    function notifyShiny() {
      if (!pendingShinyStart || !window.Shiny || typeof window.Shiny.setInputValue !== 'function') return;
      if (window.Shiny.shinyapp && typeof window.Shiny.shinyapp.isConnected === 'function' && !window.Shiny.shinyapp.isConnected()) return;
      window.Shiny.setInputValue('krigalith_started', true, {priority: 'event'});
      pendingShinyStart = false;
    }
    function enter() {
      if (entered) return;
      entered = true;
      stopGlobe();
      app.removeAttribute('aria-hidden');
      app.classList.remove('shinyjs-hide');
      app.inert = false;
      app.style.display = '';
      app.hidden = false;
      intro.classList.add('is-leaving');
      intro.setAttribute('aria-hidden', 'true');
      document.body.classList.remove('krigalith-intro-open');
      pendingShinyStart = true;
      notifyShiny();
      window.scrollTo(0,savedScroll);
      document.dispatchEvent(new CustomEvent('krigalith:workspace'));
      leavingTimer = window.setTimeout(function () {
        if (!entered) return;
        intro.hidden = true;
        intro.style.display = 'none';
        const heading = app.querySelector('h1,h2,h3');
        if (lastFocus && lastFocus.isConnected && app.contains(lastFocus) && lastFocus.getClientRects().length)
          lastFocus.focus({preventScroll:true});
        else if (heading) { heading.tabIndex = -1; heading.focus({preventScroll: true}); }
        window.dispatchEvent(new Event('resize'));
        if (window.jQuery) {
          window.jQuery(app).trigger('shown');
          window.jQuery(window).trigger('resize');
        }
        document.dispatchEvent(new CustomEvent('krigalith:started'));
      }, reducedMotion.matches ? 0 : 560);
    }
    startButton.addEventListener('click', enter);
    document.addEventListener('keydown', function (event) {
      if (!entered && event.key === 'Enter' && !event.repeat && !event.isComposing) {
        event.preventDefault();
        enter();
      }
    });
    if (window.jQuery) window.jQuery(document).on('shiny:connected.krigalith', notifyShiny);
    window.addEventListener('shiny:connected', notifyShiny);
    startButton.focus({preventScroll: true});

    function startGlobe(canvas) {
      const gl = canvas.getContext('webgl', {alpha: false, antialias: false, depth: false, preserveDrawingBuffer: true});
      if (!gl) return;
      const vertexSource = 'attribute vec2 position; void main(){gl_Position=vec4(position,0.0,1.0);}';
      const fragmentSource = `
        precision highp float;
        uniform vec2 resolution;
        uniform vec2 size;
        uniform vec2 center;
        uniform float radius;
        uniform float elapsed;
        uniform sampler2D dayMap;
        uniform sampler2D nightMap;
        float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
        vec3 starfield(vec2 pixel){
          vec3 col=vec3(0.006,0.014,0.029);
          vec2 cell=floor(pixel/5.0);
          float h=hash(cell);
          vec2 offset=vec2(hash(cell+23.0),hash(cell+61.0))*4.0+0.5;
          float distance=length(mod(pixel,5.0)-offset);
          float stars=step(0.996,h)*exp(-distance*distance/0.3);
          col+=vec3(0.44,0.60,0.77)*stars*(0.25+0.65*hash(cell+89.0));
          float bloom=exp(-length((pixel-size*vec2(0.48,0.56))/size.y)*5.5);
          return col+vec3(0.006,0.016,0.028)*bloom;
        }
        void main(){
          vec2 pixel=vec2(gl_FragCoord.x/resolution.x*size.x,(1.0-gl_FragCoord.y/resolution.y)*size.y);
          vec2 p=(pixel-center)/radius;
          float distance=length(p);
          vec3 color=starfield(pixel);
          vec3 sun=normalize(vec3(-0.90,0.48,0.18));
          if(distance<1.0){
            vec3 normal=vec3(p.x,-p.y,sqrt(max(0.0,1.0-dot(p,p))));
            float tilt=0.49;
            vec3 surface=vec3(normal.x,normal.y*cos(tilt)-normal.z*sin(tilt),normal.y*sin(tilt)+normal.z*cos(tilt));
            float longitude=atan(surface.x,surface.z)-1.65+elapsed*0.02617994;
            vec2 uv=vec2(fract(longitude/6.2831853+0.5),0.5-asin(clamp(surface.y,-1.0,1.0))/3.14159265);
            vec3 day=pow(texture2D(dayMap,uv).rgb,vec3(2.2));
            vec3 night=pow(texture2D(nightMap,uv).rgb,vec3(1.6));
            float lighting=dot(normal,sun);
            float diffuse=max(lighting,0.0);
            float nightWeight=1.0-smoothstep(-0.08,0.17,lighting);
            color=day*(0.010+0.70*pow(diffuse,1.4));
            color+=night*nightWeight*1.25*vec3(1.0,0.83,0.61);
            float rim=pow(1.0-normal.z,4.5);
            color+=vec3(0.018,0.16,0.44)*rim*(0.45+1.4*max(lighting,0.0));
            color=pow(max(color,vec3(0.0)),vec3(1.0/2.2));
            color*=1.0-smoothstep(size.y*0.96,size.y*1.25,pixel.y)*0.2;
          }else{
            float edge=(distance-1.0)*radius;
            float light=max(0.15,dot(normalize(vec3(p.x,-p.y,0.0)),sun));
            float glow=exp(-edge/3.0)*0.85+exp(-edge/12.0)*0.14+exp(-edge/40.0)*0.025;
            color+=vec3(0.22,0.60,1.0)*glow*(0.4+1.2*light);
          }
          gl_FragColor=vec4(color,1.0);
        }
      `;
      function compile(type, source) {
        const shader = gl.createShader(type);
        gl.shaderSource(shader, source);
        gl.compileShader(shader);
        if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader));
        return shader;
      }
      const program = gl.createProgram();
      gl.attachShader(program, compile(gl.VERTEX_SHADER, vertexSource));
      gl.attachShader(program, compile(gl.FRAGMENT_SHADER, fragmentSource));
      gl.linkProgram(program);
      if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
      gl.useProgram(program);
      const buffer = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1,1,-1,-1,1,-1,1,1,-1,1,1]), gl.STATIC_DRAW);
      const position = gl.getAttribLocation(program, 'position');
      gl.enableVertexAttribArray(position);
      gl.vertexAttribPointer(position, 2, gl.FLOAT, false, 0, 0);
      const uniforms = {};
      ['resolution','size','center','radius','elapsed','dayMap','nightMap'].forEach(name => { uniforms[name] = gl.getUniformLocation(program, name); });
      let loaded = 0;
      let stopped = false;
      let animationFrame = 0;
      let phase = 0;
      let lastTime = 0;
      let lastDraw = 0;
      let width = 1, height = 1;
      function resize() {
        width = intro.clientWidth; height = intro.clientHeight;
        const ratio = Math.min(window.devicePixelRatio || 1, 1.5, 2200 / Math.max(width, height));
        canvas.width = Math.max(1, Math.round(width * ratio));
        canvas.height = Math.max(1, Math.round(height * ratio));
        gl.viewport(0, 0, canvas.width, canvas.height);
        gl.uniform2f(uniforms.resolution, canvas.width, canvas.height);
        gl.uniform2f(uniforms.size, width, height);
        const radius = width * (width < 600 ? 1.0 : 0.66);
        gl.uniform2f(uniforms.center, width * 0.5, height * (width < 600 ? 0.60 : 0.62) + radius);
        gl.uniform1f(uniforms.radius, radius);
        if (loaded === 2 && !stopped) draw();
      }
      function draw() {
        gl.uniform1f(uniforms.elapsed, phase);
        gl.drawArrays(gl.TRIANGLES, 0, 6);
      }
      function tick(time) {
        animationFrame = 0;
        if (stopped || document.hidden || entered || reducedMotion.matches) return;
        if (lastTime) phase += Math.min(0.1, (time-lastTime)/1000);
        lastTime = time;
        if (time-lastDraw >= 40) { draw(); lastDraw = time; }
        animationFrame = requestAnimationFrame(tick);
      }
      function resume() {
        lastTime = 0;
        if (!stopped && !document.hidden && !entered && !reducedMotion.matches && loaded === 2 && !animationFrame)
          animationFrame = requestAnimationFrame(tick);
      }
      function load(url, unit, name) {
        const image = new Image();
        image.onload = function () {
          if (stopped || entered) return;
          const texture = gl.createTexture();
          gl.activeTexture(gl.TEXTURE0 + unit);
          gl.bindTexture(gl.TEXTURE_2D, texture);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.REPEAT);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
          gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image);
          gl.uniform1i(uniforms[name], unit);
          loaded++;
          if (loaded === 2) { resize(); draw(); intro.classList.add('globe-ready'); resume(); }
        };
        image.src = url;
      }
      load(dayTextureURL, 0, 'dayMap');
      load(nightTextureURL, 1, 'nightMap');
      resize();
      window.addEventListener('resize', resize);
      const visibility = function () {
        if (document.hidden) { cancelAnimationFrame(animationFrame); animationFrame = 0; lastTime = 0; }
        else resume();
      };
      document.addEventListener('visibilitychange', visibility);
      const motionChange = function () {
        cancelAnimationFrame(animationFrame); animationFrame = 0;
        if (loaded === 2) draw();
        resume();
      };
      reducedMotion.addEventListener('change', motionChange);
      stopGlobe = function () {
        stopped = true;
        cancelAnimationFrame(animationFrame);
        window.removeEventListener('resize', resize);
        document.removeEventListener('visibilitychange', visibility);
        reducedMotion.removeEventListener('change', motionChange);
        // Release the decorative GPU context once the workspace opens.
        const lose = gl.getExtension('WEBGL_lose_context');
        if (lose) window.setTimeout(function () { lose.loseContext(); }, reducedMotion.matches ? 0 : 600);
      };
    }
    function launchGlobe() {
      try { startGlobe(canvas); }
      catch (error) { intro.classList.add('globe-fallback'); }
    }
    launchGlobe();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init, {once: true});
  else init();
}());
