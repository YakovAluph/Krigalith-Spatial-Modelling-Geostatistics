'use strict';
const {sampler}=require('./resources.cjs');

function installControls({window, ipcMain, base, packaged, origin, createSampler=sampler}) {
  const web=window.webContents;
  let workspace=false, showMonitor=true, closed=false;
  const trusted=()=>!closed && !web.isDestroyed() && web.getURL().startsWith(origin+'/');
  const send=(topic,payload)=>{ if(trusted()) web.send(topic,payload); };
  const meter=createSampler(base,packaged, readings=>send('krigalith:readings',readings));
  const active=()=>trusted() && workspace && showMonitor && !window.isMinimized() && window.isVisible();
  const sync=()=>{
    if (closed) return;
    if (active()) {
      send('krigalith:meter',true);
      meter.start();
    } else {
      meter.stop();
      send('krigalith:meter',false);
    }
  };
  let item;
  function setWorkspace(value) {
    workspace=value;
    if(item) item.enabled=workspace;
    sync();
  }
  function status(event,value) {
    if (event.sender===web && event.senderFrame===web.mainFrame && trusted() && typeof value==='boolean') setWorkspace(value);
  }
  const reset=()=>setWorkspace(false);
  const events=['show','hide','minimize','restore'];
  for(const name of events) window.on(name,sync);
  ipcMain.on('krigalith:workspace',status);
  function resetMainFrame(event) {
    if (event.isMainFrame && !event.isSameDocument) reset();
  }
  web.on('did-start-navigation',resetMainFrame);
  web.on('render-process-gone',reset);
  function dispose(){
    if(closed)return;
    closed=true;
    meter.stop();
    ipcMain.removeListener('krigalith:workspace',status);
    web.removeListener('did-start-navigation',resetMainFrame);
    web.removeListener('render-process-gone',reset);
    for(const name of events) window.removeListener(name,sync);
  }
  window.once('closed',dispose);
  return {
    back:{id:'krigalith-home', label:'Return to Main Menu', enabled:false, accelerator:'CommandOrControl+Shift+M',
      click:()=>{if(workspace)send('krigalith:home');}},
    toggle:{id:'krigalith-meter',label:'System Monitor',type:'checkbox',checked:true,
      click:entry=>{showMonitor=entry.checked;sync();}},
    bind(menu){item=menu.getMenuItemById('krigalith-home');item.enabled=workspace;},
    dispose
  };
}
module.exports={installControls};
