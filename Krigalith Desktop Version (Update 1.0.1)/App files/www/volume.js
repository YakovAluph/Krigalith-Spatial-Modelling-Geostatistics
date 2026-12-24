(() => {
  'use strict';
  const scenes = new WeakMap();
  let ready = false;
  function register() {
    if (!window.Shiny || ready) return;
    ready = true;
    const binding = new Shiny.OutputBinding();
    binding.find = scope => window.jQuery(scope).find('.v3-shell');
    binding.renderValue = (el, data) => {
      scenes.get(el)?.();
      el.replaceChildren();
      if (!data || data.empty) {
        el.innerHTML = '<div class="v3-empty">Run a 3D analysis with Quick Preview off to explore the prediction grid.</div>';
        return;
      }
      const token = Symbol();
      el.token = token;
      scenes.set(el, () => {el.token = null;});
      import('./explorer.js').then(({mount}) => {
        if (el.token === token && el.isConnected) scenes.set(el,mount(el,data));
      }).catch(error => {
        if (el.token === token) el.textContent = 'The viewer could not start. The grid is still available for download. '+error.message;
      });
    };
    Shiny.outputBindings.register(binding, 'krigalith.volume', 10);
    window.jQuery(document).on('shiny:unbound', e => { if(scenes.has(e.target)) {scenes.get(e.target)();scenes.delete(e.target);} });
    Shiny.addCustomMessageHandler('v3-focus', message => {
      setTimeout(()=>{ if(!document.body.classList.contains('krigalith-intro-open')) document.getElementById('v3Scene')?.scrollIntoView({block:'start'}); },350);
    });
  }
  register();
  document.addEventListener('DOMContentLoaded',register,{once:true});
})();
