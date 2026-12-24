(function() {
  'use strict';
  let registered = false;
  function register() {
    if (registered || !window.Shiny || typeof window.Shiny.addCustomMessageHandler !== 'function') return;
    registered = true;
    window.Shiny.addCustomMessageHandler('krigalith-progress', function(message) {
      const label = document.getElementById('analysisProgressLabel');
      const bar = document.getElementById('analysisProgressBar');
      if (label) label.textContent = message.detail || 'Running geostatistical analysis';
      if (bar) {
        const percent = Math.round(Math.max(0, Math.min(1, Number(message.value) || 0)) * 100);
        bar.style.width = percent + '%';
        bar.setAttribute('aria-valuenow', String(percent));
        bar.setAttribute('aria-valuetext', (message.detail || 'Analysis') + ': ' + percent + '%');
      }
      if (message.reveal) requestAnimationFrame(function() {
        const panel = document.getElementById('analysisProgress');
        if (panel) panel.scrollIntoView({block: 'nearest', behavior: 'instant'});
      });
    });
  }
  function init() {
    register();
    if (window.jQuery) window.jQuery(document).on('shiny:connected.krigalith-controls', register);
    window.addEventListener('shiny:connected', register);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init, {once:true});
  else init();
}());
