'use strict';
// This sandboxed preload uses only isolated-world DOM access. It never
// exposes Electron, process control, file paths or raw counters to the page.
const {ipcRenderer}=require('electron');
if (process.isMainFrame && location.protocol==='http:' && location.hostname==='127.0.0.1') {
  let inside=false, enabled=false;
  let panel;
  function init(){
    if(!document.getElementById('krigalith-intro')) return;
    const host=document.createElement('aside');
    host.id='krigalith-system-monitor';
    host.hidden=true;
    host.setAttribute('aria-label','Live computer usage');
    const style=document.createElement('style');
    style.textContent=`
      body.krigalith-meter-space {padding-bottom:44px!important}
      body.krigalith-meter-space #analysisProgress {scroll-margin-bottom:50px}
      #krigalith-system-monitor {position:fixed;z-index:7000;left:0;bottom:0;right:0;display:block;isolation:isolate}
      #krigalith-system-monitor[hidden],.krigalith-intro-open #krigalith-system-monitor {display:none!important}
      #krigalith-system-monitor[data-full] {position:fixed;z-index:12000;left:50%;right:auto;bottom:24px;transform:translateX(-50%);width:max-content;pointer-events:none}
      .v3-shell:fullscreen:has(#krigalith-system-monitor) {padding-bottom:51px}
      .v3-shell:fullscreen #krigalith-system-monitor[data-full] {bottom:6px}
    `;
    document.head.append(style);
    // Avoid collisions with Shiny bindings, Bootstrap and Leaflet's CSS.
    const root=host.attachShadow({mode:'open'});
    root.innerHTML=`
    <style>
      :host{--bg:#f8fbfd;--fg:#1c3949;--muted:#526b7a;--line:#ccdce5;--track:#dee8ee;--live:#16816c;--ram:#148779;--cpu:#2876ad;--gpu:#8661bd}
      :host([data-night]),:host([data-full]){--bg:#111f2b;--fg:#e2edf3;--muted:#abc0ce;--line:#324657;--track:#2e4351;--live:#67d6b5;--ram:#57cbb7;--cpu:#72baf6;--gpu:#bd9bf5}
      .strip{display:flex;align-items:center;justify-content:space-between;gap:18px;padding:0 22px;height:39px;background:var(--bg);
        border-top:1px solid var(--line);color:var(--fg);font:500 12px/1.25 "Krigalith Grotesk","Segoe UI",sans-serif;box-sizing:border-box}
      .state,.readings,.pair{display:flex;align-items:center;white-space:nowrap}
      .state{gap:9px;color:var(--muted);font-size:12px}
      .state svg{color:var(--live)}
      .state span{font-weight:600;color:var(--fg)}
      .state small{font-size:11px;border-left:1px solid var(--line);padding-left:10px}
      .readings{gap:20px}
      .pair{gap:8px;min-height:30px}
      .pair b{font-size:11px;font-weight:600;color:var(--muted);letter-spacing:.05em}
      .pair strong{min-width:34px;text-align:right;font:600 12px/1.2 "Segoe UI",Arial,sans-serif;font-variant-numeric:tabular-nums}
      .pair em{color:var(--muted);font-size:11px;font-style:normal;font-variant-numeric:tabular-nums}
      .bar{height:5px;width:66px;background:var(--track);border-radius:4px;overflow:hidden}
      .fill{height:100%;display:block;border-radius:4px;background:var(--accent);transition:width .24s ease-out;width:0}
      .pair[data-empty] .bar{opacity:.55}
      :host([data-full]) .strip{padding:0 16px;height:33px;border:1px solid var(--line);border-radius:9px;opacity:.96}
      :host([data-full]) .state,:host([data-full]) em{display:none}
      @media(max-width:900px){.strip{padding:0 14px}.state small,.pair em{display:none}.readings{gap:14px}.bar{width:52px}}
      @media(max-width:640px){.state,.bar{display:none}.readings{width:100%;justify-content:space-around}.pair{gap:4px}}
      @media(prefers-reduced-motion:reduce){.fill{transition:none}}
    </style>
    <div class="strip">
      <div class="state" title="System-wide usage · refreshed once per second">
        <svg width="19" height="18" viewBox="0 0 20 18" fill="none" aria-hidden="true"><path d="M1 10h4l3-7 4 12 3-7 1 2h3" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
        <span>System</span><small>Live</small>
      </div>
      <div class="readings"></div>
    </div>`;
    const fields={};
    for (const name of ['ram','cpu','gpu']) {
      const entry=document.createElement('div');
      entry.className='pair';
      entry.style.setProperty('--accent','var(--'+name+')');
      entry.innerHTML='<b>'+name.toUpperCase()+'</b><span class="bar" aria-hidden="true"><i class="fill"></i></span><strong>—</strong>';
      if(name==='ram') entry.append(document.createElement('em'));
      root.querySelector('.readings').append(entry);
      fields[name]={entry,bar:entry.querySelector('.fill'),value:entry.querySelector('strong')};
    }
    function place(){
      const full=document.fullscreenElement||document.querySelector('.krigalith-map-expanded');
      const target=full || document.body;
      if(host.parentNode!==target)target.append(host);
      host.toggleAttribute('data-full',!!full);
      host.toggleAttribute('data-night',document.documentElement.classList.contains('krigalith-night'));
      host.hidden=!enabled || !inside;
      document.body.classList.toggle('krigalith-meter-space',!host.hidden && !full);
    }
    const state=root.querySelector('.state small');
    const progress=document.getElementById('analysisProgress');
    function activity(){
      const running=progress && getComputedStyle(progress).display!=='none' && !progress.classList.contains('shinyjs-hide');
      state.textContent=running?'Analysing':document.documentElement.classList.contains('shiny-busy')?'Processing':'Live';
    }
    if(progress) new MutationObserver(activity).observe(progress,{attributes:true,attributeFilter:['style','class']});
    new MutationObserver(()=>{place();activity();}).observe(document.documentElement,{attributes:true,attributeFilter:['class']});
    new MutationObserver(place).observe(document.body,{attributes:true,attributeFilter:['class']});
    document.addEventListener('fullscreenchange',place);
    function display(data){
      for(const name of Object.keys(fields)){
        const field=fields[name],v=data[name];
        const present=Number.isFinite(v) && v>=0 && v<=100;
        field.value.textContent=present?v+'%':'—';
        field.bar.style.width=(present?v:0)+'%';
        field.entry.toggleAttribute('data-empty',!present);
        field.entry.title=name==='gpu'?(present?'Busiest GPU engine across all applications':'Waiting for GPU counters or unavailable on this computer'):
          name==='ram'?'Physical memory in use across the computer':'CPU usage across all logical processors';
      }
      root.querySelector('em').textContent=Number.isFinite(data.usedGiB) && data.totalGiB>0?
        data.usedGiB.toFixed(1)+' / '+data.totalGiB.toFixed(1)+' GiB':'';
    }
    panel={place,display};
    function workspace(value){
      inside=value;
      if(!value) enabled=false;
      place();activity();
      ipcRenderer.send('krigalith:workspace',value);
    }
    document.addEventListener('krigalith:workspace',()=>workspace(true));
    document.addEventListener('krigalith:menu',()=>workspace(false));
    workspace(!document.getElementById('krigalith-app').hasAttribute('aria-hidden'));
  }
  ipcRenderer.on('krigalith:home',()=>{if(inside)document.dispatchEvent(new CustomEvent('krigalith:return'));});
  ipcRenderer.on('krigalith:meter',(_event,show)=>{
    enabled=show===true;
    if(!enabled) panel?.display({});
    panel?.place();
  });
  ipcRenderer.on('krigalith:readings',(_event,readings)=>{ if(inside && enabled) panel?.display(readings); });
  document.addEventListener('DOMContentLoaded',init,{once:true});
}
