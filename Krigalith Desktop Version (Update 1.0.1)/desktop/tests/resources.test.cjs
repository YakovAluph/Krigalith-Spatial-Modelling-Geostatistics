'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {EventEmitter}=require('node:events');
const {PassThrough}=require('node:stream');
const {cpuSnapshot,usage,gpuReader,sampler}=require('../resources.cjs');
const {installControls}=require('../controls.cjs');

const GiB=1024**3;
const core=(user,idle)=>({times:{user,idle,nice:0,sys:0,irq:0}});
test('host CPU deltas, physical memory, and missing samples',()=>{
  const a=cpuSnapshot([core(10,50),core(20,40)]);
  const b=cpuSnapshot([core(110,50),core(40,120)]);
  assert.deepEqual(usage(a,b,16*GiB,4*GiB),{ram:75,cpu:60,usedGiB:12,totalGiB:16});
  assert.equal(usage(a,a,8,4).cpu,null);
  assert.equal(usage(a,cpuSnapshot([]),1,2).ram,null);
  assert.equal(usage(b,a,2,0).cpu,null);
});

test('GPU reader handles split output, unsupported counters, stale data and cleanup',()=>{
  const child=Object.assign(new EventEmitter(), {stdout:new PassThrough(),stdin:new PassThrough(),exitCode:null,kill(){this.killed=true;}});
  let now=0, requests=0;
  child.stdin.on('data',()=>requests++);
  const reader=gpuReader('native file.exe',(file,args,options)=>{
    assert.equal(options.shell,false);assert.deepEqual(args,[]);
    assert.equal(file,'native file.exe');return child;
  },()=>now);
  assert.equal(reader.read(),null);
  child.stdout.write('8');assert.equal(reader.read(),null);
  assert.equal(requests,1);
  child.stdout.write('3\r\n');assert.equal(reader.read(),83);
  child.stdout.write('0\n');assert.equal(reader.read(),0);
  child.stdout.write('-1\n');assert.equal(reader.read(),null);
  child.stdout.write('160\n');assert.equal(reader.read(),null);
  child.stdout.write('22\n');assert.equal(reader.read(),22);
  now=2800;assert.equal(reader.read(),null);
  now=5400;assert.equal(reader.read(),null);assert(child.killed);
  reader.close();
  assert.equal(gpuReader('missing',()=>{throw Error('not available');}).read(),null);
});

test('one monitor per session, multiple stop and start cycles',t=>{
  t.mock.timers.enable({apis:['setInterval']});
  let opens=0, closes=0, ticks=0;
  const readings=[];
  const s=sampler('/app resources',true,x=>readings.push(x),{
    system:{cpus(){ticks++;return [core(3*ticks,ticks)];},totalmem:()=>20*GiB,freemem:()=>5*GiB,platform:()=> 'win32'},
    reader:file=>{assert.match(file,/krigalith-gpu.exe$/);opens++;return {read:()=>49,close(){closes++;}};}
  });
  s.start();s.start();assert.equal(opens,1);
  t.mock.timers.tick(1000);assert.equal(readings.length,2);
  assert.deepEqual(readings[1],{ram:75,cpu:75,usedGiB:15,totalGiB:20,gpu:49});
  s.stop();s.stop();t.mock.timers.tick(4000);assert.equal(readings.length,2);
  s.start();s.stop();assert.equal(opens,2);assert.equal(closes,2);
});

test('menu navigation and telemetry only use the trusted top-level application',()=>{
  let active=false, minimized=false;
  const sent=[],origin='http://127.0.0.1:4444';
  const web=Object.assign(new EventEmitter(),{mainFrame:{},getURL:()=>origin+'/',isDestroyed:()=>false,send:(...x)=>sent.push(x)});
  const window=Object.assign(new EventEmitter(),{webContents:web,isMinimized:()=>minimized,isVisible:()=>true});
  const ipcMain=new EventEmitter();
  const controls=installControls({window,ipcMain,origin,createSampler:()=>({start(){active=true;},stop(){active=false;}})});
  const item={};controls.bind({getMenuItemById:()=>item});assert(!item.enabled);
  const notify=(v,frame=web.mainFrame)=>ipcMain.emit('krigalith:workspace',{sender:web,senderFrame:frame},v);
  notify(true,{});assert(!active);
  notify(true);assert(active && item.enabled);
  controls.back.click();assert.equal(sent.at(-1)[0],'krigalith:home');
  notify(false);assert(!active && !item.enabled);
  notify(true);minimized=true;window.emit('minimize');assert(!active);
  minimized=false;window.emit('restore');assert(active);
  controls.toggle.click({checked:false});assert(!active);
  notify(false);notify(true);assert(!active);
  controls.toggle.click({checked:true});assert(active);
  web.emit('render-process-gone');assert(!active);
  web.getURL=()=>origin+'0/';notify(true);assert(!active);
  window.emit('closed');assert.equal(ipcMain.listenerCount('krigalith:workspace'),0);
});
