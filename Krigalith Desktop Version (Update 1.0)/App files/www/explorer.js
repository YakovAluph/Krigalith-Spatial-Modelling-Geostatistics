// The viewer gets a regular XY lattice and the completed predictions once.
// Array order is east first, then north, then increasing level. No refit on view changes.
const number = x => Number.isFinite(x) ? Number(x.toPrecision(5)).toString() : '–';
const metres = x => Number.isFinite(x) ? Number(x.toFixed(2)).toString()+' m' : '–';
const graduations = {p:['#342a83','#225ea8','#159cbc','#40c2a2','#acd95f','#ffdb59','#ff8042','#ef4562'],
                     s:['#381669','#873e94','#d75669','#ffad56','#fff0b4']};
function extent(a) {
  let lo=Infinity, hi=-Infinity;
  for (const v of a) if (Number.isFinite(v)) {lo=Math.min(v,lo); hi=Math.max(v,hi);}
  return [lo,hi];
}
function palette(key) {
  const stops=graduations[key].map(c=>[1,3,5].map(i=>parseInt(c.slice(i,i+2),16)));
  return Array.from({length:256},(_,i)=>{
    let f=i/255*(stops.length-1), j=Math.min(stops.length-2,Math.floor(f));
    return stops[j].map((v,k)=>Math.round(v+(stops[j+1][k]-v)*(f-j)));
  });
}
export function mount(el,d) {
  el.innerHTML=`
    <div class="v3-top">
      <div><div class="v3-eyebrow">3D KRIGING</div><div class="v3-title"></div><div class="v3-stats"></div></div>
      <div class="v3-legend"><span></span><div class="v3-ramp"><span></span><div class="v3-scale"></div><span></span></div></div>
    </div>
    <div class="v3-toolbar">
      <div class="v3-options" aria-label="Geometry">
        <button type="button" data-mode="cloud">Volume</button><button type="button" data-mode="layer">Layer</button>
        <button type="button" data-mode="ew">E–W section</button><button type="button" data-mode="ns">N–S section</button>
      </div>
      <div class="v3-options">
        <select aria-label="Colour by" data-ui="metric"><option value="p">Prediction</option><option value="s">Kriging SD</option></select>
        <button type="button" data-ui="home">Home</button><button type="button" data-ui="full">Full screen</button>
      </div>
    </div>
    <div class="v3-stage"><canvas aria-label="Interactive kriging volume"></canvas><span class="v3-tag"></span>
       <span class="v3-help">Drag to orbit · Scroll to zoom · Right-drag to pan · Click to inspect</span></div>
    <div class="v3-bottom">
      <div><div class="v3-units"><span data-ui="caption"></span><strong data-ui="current"></strong></div>
        <input type="range" min="0" step="1" data-ui="slice" aria-label="Slice position"></div>
      <div class="v3-filter">
        <div class="v3-units"><span>Show values ≥</span><strong data-ui="minValue"></strong></div>
        <input type="range" min="0" max="100" value="0" step="1" data-ui="minimum" aria-label="Minimum displayed value">
      </div>
      <div class="v3-options">
        <label><input type="checkbox" data-ui="ground" checked>Ground</label>
        <label><input type="checkbox" data-ui="samples">Samples</label>
        <label>View Z <select data-ui="stretch"><option value="1">1×</option><option value="2">2×</option><option value="5">5×</option><option value="10">10×</option><option value="25">25×</option><option value="100">100×</option></select></label>
      </div>
    </div>
    <div class="v3-read"><span data-ui="probe"></span><strong data-ui="estimate"></strong></div>
    <div class="v3-note" hidden></div>
    <details class="v3-google"><summary>Google Maps · Check a surface elevation</summary>
      <p>Optional online view. Layer shows the selected level on Google Maps. Volume shows the lowest visible level. Sections keep the last selected horizontal layer. Click the map to check a ground elevation. Google elevations stay in this panel and never enter the model or downloads.</p>
      <p>The embedded Google view receives grid positions and layer colours. Google receives map requests and clicked coordinates. Use a restricted Maps JavaScript and Elevation API key. Billing may apply.</p>
      <div class="v3-options"><button type="button" data-ui="open">Open Google view</button>
      <a href="https://www.google.com/help/terms_maps/" target="_blank" rel="noopener">Google Maps terms</a>
      <a href="https://policies.google.com/privacy" target="_blank" rel="noopener">Privacy</a></div>
    </details>`;
  const q=s=>el.querySelector(s), ui=name=>q('[data-ui="'+name+'"]');
  const n=d.n, plane=n*n, nz=d.levels.length, local=d.terrain==='local',sea=d.terrain==='sea';
  const datum=d.absolute?'MSL':'from ground';
  const groundLabel={sea:'Ground unknown',local:'Local zero',survey:'Survey ground · IDW',flat:'Flat ground',dem:'GeoTIFF ground'}[d.terrain];
  const lim={p:extent(d.p),s:extent(d.s)}, ramp={p:palette('p'),s:palette('s')};
  const state={metric:'p',mode:nz===1?'layer':'cloud',layer:Math.floor(nz/2),ew:Math.floor(n/2),ns:Math.floor(n/2),
    stretch:1,ground:true,samples:false,cloud:0,minimum:0};
  if(sea){state.ground=false;ui('ground').checked=false;ui('ground').parentElement.hidden=true;}
  const ix=i=>i%plane, layer=i=>Math.floor(i/plane);
  const height=i=>d.levels[layer(i)]+(d.absolute?0:d.ground[ix(i)]);
  function color(i) {
    const m=state.metric,[a,b]=lim[m];
    return ramp[m][a===b ? 127 : Math.round(255*(d[m][i]-a)/(b-a))];
  }
  q('.v3-title').textContent=d.label;
  q('.v3-stats').textContent=d.model+' · '+d.count.toLocaleString()+' estimates · '+n+' × '+n+' × '+nz+' · Model Z ×'+d.multiplier;
  const warnings=[];
  if (d.outside) warnings.push(d.outside.toLocaleString()+' estimates extend beyond the sampled elevation range.');
  if (d.failed) warnings.push(d.failed.toLocaleString()+' locations inside the mask have no valid estimate.');
  if (d.model.includes('Nugget')) warnings.push('The nugget baseline shows no fitted spatial continuity.');
  if (d.obs.total>d.obs.x.length) warnings.push('Showing '+d.obs.x.length+' of '+d.obs.total+' samples.');
  if (warnings.length) {q('.v3-note').hidden=false;q('.v3-note').textContent=warnings.join(' ');}
  let view=null,disposed=false,google=null,channel=null;
  const stage=q('.v3-stage'), canvas=q('canvas');
  function inspect(i) {
    if (!Number.isFinite(d.p[i])) return;
    const j=ix(i),z=height(i);
    ui('probe').textContent=d.lat[j].toFixed(5)+'°, '+d.lon[j].toFixed(5)+'°'+(sea?'':'  ·  '+metres(z-d.ground[j])+' from ground')+
      (local?'':'  ·  '+metres(z)+' MSL');
    ui('estimate').textContent='Estimate '+number(d.p[i])+'   ·   SD (model) '+number(d.s[i]);
  }
  function minimum() {
    const [a,b]=lim[state.metric];
    return a+(b-a)*state.minimum/100;
  }
  function visible(i) {
    if (state.mode==='cloud' && d[state.metric][i]<minimum()) return false;
    if (!Number.isFinite(d.p[i])) return false;
    const j=ix(i);
    switch (state.mode) {
      case 'layer':return layer(i)===state.layer;
      case 'ew':return Math.floor(j/n)===state.ew;
      case 'ns':return j%n===state.ns;
      default:return layer(i)>=state.cloud;
    }
  }
  function sendMap() {
    if(!channel) return;
    const k=state.mode==='cloud'?state.cloud:state.layer;
    const colors=d.ground.map((_,j)=>{const i=k*plane+j;return Number.isFinite(d.p[i])&&(state.mode!=='cloud'||visible(i))?'rgb('+color(i).join(',')+')':null;});
    channel.postMessage({lon:d.lon,lat:d.lat,n,colors,caption:metres(d.levels[k])+' '+datum+' · '+ui('metric').selectedOptions[0].textContent});
  }
  ui('open').onclick=()=>{
    if (google) {channel?.close();channel=null;google.remove();google=null;ui('open').textContent='Open Google view';return;}
    google=document.createElement('iframe');
    google.title='Google Maps ground check';
    google.sandbox='allow-scripts allow-popups allow-popups-to-escape-sandbox';
    google.onload=()=>{
      if(!google) return;
      const ports=new MessageChannel();channel=ports.port1;
      google.contentWindow.postMessage('krigalith-grid','*',[ports.port2]);
      sendMap();
    };
    google.src='ground.html';
    q('.v3-google').append(google);
    ui('open').textContent='Close Google view';
  };
  q('.v3-google').ontoggle=()=>{if(!q('.v3-google').open && google) ui('open').click();};
  function refresh() {
    const mode=state.mode, vertical=mode==='ew'||mode==='ns';
    const k=state[mode],m=state.metric;
    for(const button of el.querySelectorAll('[data-mode]')) {
      const active=mode===button.dataset.mode;
      button.classList.toggle('v3-on',active);
      button.setAttribute('aria-pressed',String(active));
      button.disabled=(nz===1&&button.dataset.mode!=='layer')||(view?.flat && button.dataset.mode==='cloud');
    }
    q('.v3-legend span').textContent=m==='s'?'SD · model scale':'Prediction';
    q('.v3-scale').style.background='linear-gradient(90deg,'+graduations[m].join(',')+')';
    q('.v3-ramp span:first-child').textContent=number(lim[m][0]);
    q('.v3-ramp span:last-child').textContent=number(lim[m][1]);
    q('.v3-tag').textContent=groundLabel+'  /  '+(d.absolute?'Sea-level layers':'Ground-relative layers');
    q('.v3-filter').hidden=mode!=='cloud';
    ui('minValue').textContent=number(minimum());
    ui('slice').max=vertical?n-1:nz-1;ui('slice').value=k;ui('slice').disabled=Number(ui('slice').max)===0;
    ui('caption').textContent=({cloud:'Show from this level up',layer:'Layer height',ew:'Northing',ns:'Easting'})[mode];
    ui('current').textContent=vertical?metres(d[mode==='ew'?'y':'x'][k]):metres(d.levels[k])+' '+datum;
    let centre=-1,dist=Infinity;
    for(let i=0;i<d.p.length;i++) if(visible(i)){
      const j=ix(i),r=(j%n-n/2)**2+(Math.floor(j/n)-n/2)**2+(layer(i)-nz/2)**2;
      if(r<dist){dist=r;centre=i;}
    }
    if(centre>=0) inspect(centre);
    else {ui('probe').textContent='No estimates in view. Adjust the sliders.';ui('estimate').textContent='';}
    view?.draw();sendMap();
  }
  for (const b of el.querySelectorAll('[data-mode]')) b.onclick=()=>{state.mode=b.dataset.mode;refresh();};
  ui('metric').onchange=()=>{state.metric=ui('metric').value;state.minimum=0;ui('minimum').value=0;refresh();};
  ui('minimum').oninput=()=>{state.minimum=Number(ui('minimum').value);refresh();};
  ui('slice').oninput=()=>{state[state.mode]=Number(ui('slice').value);refresh();};
  ui('stretch').onchange=()=>{state.stretch=Number(ui('stretch').value);refresh();view?.home();};
  for (const name of ['ground','samples']) ui(name).onchange=()=>{state[name]=ui(name).checked;refresh();};
  ui('home').onclick=()=>{state.cloud=state.minimum=0;ui('minimum').value=0;refresh();view?.home();};
  ui('full').onclick=()=>document.fullscreenElement?document.exitFullscreen():el.requestFullscreen();
  el.onfullscreenchange=()=>{ui('full').textContent=document.fullscreenElement?'Exit full screen':'Full screen';};
  const args={stage,canvas,d,state,visible,inspect,color,height,metres};
  function fallback() {
    if(disposed)return;
    state.mode='layer';
    if(canvas.getContext('2d')===null){args.canvas=canvas.cloneNode();canvas.replaceWith(args.canvas);}
    view=flatView(args);
    q('.v3-help').textContent='WebGL 2 unavailable · Plan and section view · Click to inspect';
    for(const name of ['stretch','ground','samples']) ui(name).disabled=true;
    refresh();
  }
  refresh();
  if(!window.WebGL2RenderingContext || !canvas.getContext('webgl2',{antialias:true,alpha:true})) fallback();
  else import('./scene.js').then(({createView})=>{
    if(disposed)return;
    view=createView(args);refresh();view.home();
  }).catch(error=>{console.warn('3D rendering unavailable',error);fallback();});
  return ()=>{disposed=true;channel?.close();google?.remove();view?.dispose();el.onfullscreenchange=null;};
}

function flatView({canvas,stage,d,state,visible,color,inspect}) {
  const ctx=canvas.getContext('2d'),n=d.n,N=n*n;
  let rows,cols,idx;
  function draw(){
    const w=canvas.width=stage.clientWidth,h=canvas.height=stage.clientHeight;
    const horizontal=state.mode==='layer';
    rows=horizontal?n:d.levels.length;cols=n;
    idx=(a,b)=>horizontal?N*state.layer+b*n+a:b*N+(state.mode==='ew'?state.ew*n+a:a*n+state.ns);
    for(let a=0;a<cols;a++)for(let b=0;b<rows;b++){
      const i=idx(a,b);
      if(!visible(i)) continue;
      ctx.fillStyle='rgb('+color(i).join(',')+')';
      ctx.fillRect(35+a*(w-70)/cols,40+(rows-1-b)*(h-80)/rows,(w-70)/cols+0.6,(h-80)/rows+0.6);
    }
    ctx.fillStyle='#ccdfef';ctx.font='12px sans-serif';
    ctx.fillText(horizontal?'N ↑    E →':(d.absolute?'MSL':'Height from ground')+' ↑    '+(state.mode==='ew'?'E':'N')+' →',w-190,23);
  }
  canvas.onclick=e=>{
    const a=Math.floor((e.offsetX-35)*cols/(canvas.width-70)),b=rows-1-Math.floor((e.offsetY-40)*rows/(canvas.height-80));
    if(a>=0&&b>=0&&a<cols&&b<rows)inspect(idx(a,b));
  };
  const observer=new ResizeObserver(draw);observer.observe(stage);
  return {flat:true,draw,home:draw,dispose:()=>observer.disconnect()};
}
