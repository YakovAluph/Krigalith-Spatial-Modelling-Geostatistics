(function() {
  'use strict';
  const preferenceKey = 'krigalith:night-mode';
  const maps = new Set();
  let night = false;
  function preferredMode() {
    try {
      const saved = localStorage.getItem(preferenceKey);
      if (saved === 'true' || saved === 'false') return saved === 'true';
    } catch (error) { /* Private/embedded browsers can deny preference storage. */ }
    return !!(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches);
  }
  function selectedBase(el) {
    return Array.from(el.querySelectorAll('.leaflet-control-layers-base label')).find(function(label) {
      const radio = label.querySelector('input');
      return radio && radio.checked;
    });
  }
  function themeMap(entry) {
    if (!entry.el.isConnected) { maps.delete(entry); return; }
    const selected = selectedBase(entry.el);
    if (!selected) return;
    const name = selected.textContent.trim();
    // Respect a user's explicit Satellite/Topography choice.
    const target = night && name === 'Roadmap' ? 'Night map' : !night && name === 'Night map' ? 'Roadmap' : null;
    if (!target) return;
    const label = Array.from(entry.el.querySelectorAll('.leaflet-control-layers-base label')).find(function(item) {
      return item.textContent.trim() === target;
    });
    if (label) label.querySelector('input').click();
  }
  function apply(value, remember) {
    night = !!value;
    document.documentElement.classList.toggle('krigalith-night', night);
    const checkbox = document.getElementById('nightMode');
    if (checkbox) checkbox.checked = night;
    if (remember) {
      try { localStorage.setItem(preferenceKey, String(night)); } catch (error) {}
    }
    maps.forEach(themeMap);
  }
  window.KrigalithTheme = {
    attachMap: function(map, el) {
      for (const entry of maps) {
        if (entry.map === map && entry.el === el) { themeMap(entry); return; }
      }
      const entry = {map:map, el:el};
      maps.add(entry);
      map.whenReady(function() { themeMap(entry); });
      map.on('unload', function() { maps.delete(entry); });
    }
  };
  apply(preferredMode(), false);
  function init() {
    const checkbox = document.getElementById('nightMode');
    if (!checkbox) return;
    checkbox.checked = night;
    checkbox.addEventListener('change', function() { apply(checkbox.checked, true); });
    function syncShiny() {
      if (window.Shiny && typeof window.Shiny.setInputValue === 'function')
        window.Shiny.setInputValue('nightMode', night, {priority:'event'});
    }
    if (window.jQuery) window.jQuery(document).on('shiny:connected.krigalith-appearance', syncShiny);
    window.addEventListener('shiny:connected', syncShiny);
    if (window.Shiny && window.Shiny.shinyapp && window.Shiny.shinyapp.isConnected()) syncShiny();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init, {once:true});
  else init();
}());
