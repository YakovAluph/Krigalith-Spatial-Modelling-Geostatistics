function(el, x) {
  'use strict';
  const map = this;
  if (window.KrigalithTheme) window.KrigalithTheme.attachMap(map, el);
  el.classList.add('krigalith-map-fullscreen-host');
  let expanded = false;
  let view = null;
  let disposed = false;
  const nativeElement = () => document.fullscreenElement || document.webkitFullscreenElement;
  const control = L.control({position: 'topleft'});
  const expandIcon = '<svg viewBox="0 0 24 24" width="18" height="18" fill="none" aria-hidden="true"><path d="M9 4H4v5m11-5h5v5M4 15v5h5m11-5v5h-5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  const contractIcon = '<svg viewBox="0 0 24 24" width="18" height="18" fill="none" aria-hidden="true"><path d="M4 9h5V4m6 0v5h5M9 20v-5H4m16 0h-5v5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  let button;
  function rememberView() {
    if (map._loaded) view = {center: map.getCenter(), zoom: map.getZoom()};
  }
  function refresh() {
    if (disposed) return;
    const saved = view;
    const active = expanded || nativeElement() === el;
    button.title = active ? 'Exit full screen (Esc)' : 'Enter full screen';
    button.setAttribute('aria-label', active ? 'Exit full screen' : 'Enter full screen');
    button.setAttribute('aria-pressed', String(active));
    button.innerHTML = active ? contractIcon : expandIcon;
    requestAnimationFrame(function() {
      if (disposed || !map._loaded) return;
      map.invalidateSize({pan: false, animate: false});
      if (saved) map.setView(saved.center, saved.zoom, {animate: false});
    });
  }
  function setExpanded(value) {
    expanded = value;
    el.classList.toggle('krigalith-map-expanded', value);
    document.body.classList.toggle('krigalith-map-fullscreen-open', value);
    refresh();
  }
  async function toggle() {
    rememberView();
    if (expanded) { setExpanded(false); return; }
    if (nativeElement() === el) {
      const exit = document.exitFullscreen || document.webkitExitFullscreen;
      try { await exit.call(document); } catch (error) { refresh(); }
      return;
    }
    const enter = el.requestFullscreen || el.webkitRequestFullscreen;
    if (enter) {
      try { await enter.call(el); refresh(); return; }
      catch (error) { /* Embedded viewers can deny native fullscreen. */ }
    }
    // In browsers/viewers without native fullscreen, expand within the page.
    setExpanded(true);
  }
  function onFullscreenChange() { refresh(); }
  function onKey(event) {
    if (event.key === 'Escape' && (expanded || nativeElement() === el)) {
      rememberView();
      if (expanded) setExpanded(false);
      else {
        const exit = document.exitFullscreen || document.webkitExitFullscreen;
        if (exit) Promise.resolve(exit.call(document)).catch(function() { refresh(); });
      }
      event.preventDefault();
      button.focus({preventScroll: true});
    }
  }
  control.onAdd = function() {
    const container = L.DomUtil.create('div', 'leaflet-bar krigalith-fullscreen-control');
    button = L.DomUtil.create('button', 'krigalith-fullscreen-button', container);
    button.type = 'button';
    button.title = 'Enter full screen';
    button.setAttribute('aria-label', 'Enter full screen');
    button.setAttribute('aria-pressed', 'false');
    button.innerHTML = expandIcon;
    L.DomEvent.disableClickPropagation(container);
    L.DomEvent.disableScrollPropagation(container);
    L.DomEvent.on(button, 'click', function(event) {
      L.DomEvent.stop(event);
      toggle();
    });
    return container;
  };
  control.addTo(map);
  map.whenReady(rememberView);
  map.on('moveend zoomend', rememberView);
  document.addEventListener('fullscreenchange', onFullscreenChange);
  document.addEventListener('webkitfullscreenchange', onFullscreenChange);
  document.addEventListener('keydown', onKey);
  map.on('unload', function() {
    disposed = true;
    document.removeEventListener('fullscreenchange', onFullscreenChange);
    document.removeEventListener('webkitfullscreenchange', onFullscreenChange);
    document.removeEventListener('keydown', onKey);
    document.body.classList.remove('krigalith-map-fullscreen-open');
    el.classList.remove('krigalith-map-expanded');
    map.off('moveend zoomend', rememberView);
    if (nativeElement() === el) {
      const exit = document.exitFullscreen || document.webkitExitFullscreen;
      if (exit) Promise.resolve(exit.call(document)).catch(function() {});
    }
  });
}
