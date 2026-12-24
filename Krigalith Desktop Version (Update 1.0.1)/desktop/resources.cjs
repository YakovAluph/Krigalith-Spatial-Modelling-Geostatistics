'use strict';
const os = require('node:os');
const path = require('node:path');
const {spawn} = require('node:child_process');

const percent = n => Number.isFinite(n) ? Math.max(0, Math.min(100, Math.round(n))) : null;

function cpuSnapshot(cpus) {
  let total=0, idle=0;
  for (const {times:t} of cpus) {
    total += t.user + t.nice + t.sys + t.idle + t.irq;
    idle += t.idle;
  }
  return {count:cpus.length, total, idle};
}

function usage(previous, current, total, free) {
  const dt=current.total-previous.total, di=current.idle-previous.idle;
  return {
    cpu: previous.count===current.count && dt>0 && di>=0 && di<=dt ? percent(100*(dt-di)/dt) : null,
    ram: total>0 && free>=0 && free<=total ? percent(100*(total-free)/total) : null,
    usedGiB: (total-free)/1073741824, totalGiB: total/1073741824
  };
}

// One persistent process reads native Windows performance counters. Only an
// aggregate percentage crosses the pipe. No shell, WMI polling or elevation.
function gpuReader(file, launch=spawn, clock=Date.now) {
  let child;
  try { child=launch(file,[],{windowsHide:true,shell:false,stdio:['pipe','pipe','ignore']}); }
  catch {return {read:()=>null,close:()=>{}};}
  let alive=true, pending=false, tail='', last=null, received=0, requested=0;
  const close=()=>{
    if (!alive) return;
    alive=false;
    child.stdin.end();
    if (child.exitCode===null && !child.killed) child.kill();
  };
  child.once('error',()=>{alive=false;});
  child.once('exit',()=>{alive=false;});
  child.stdin.on('error',close);
  child.stdout.on('error',close);
  child.stdout.setEncoding('ascii');
  child.stdout.on('data',chunk=>{
    tail+=chunk;
    if (tail.length>64) return close();
    const rows=tail.split('\n');
    tail=rows.pop();
    for (const row of rows) {
      const v=row.trim();
      last=/^\d{1,3}$/.test(v) && Number(v)<=100 ? Number(v) : null;
      received=clock();
      pending=false;
    }
  });
  return {
    read() {
      if (!alive) return null;
      const t=clock();
      if (pending && t-requested>5000) {close();return null;}
      if (!pending) {
        pending=true;
        requested=t;
        child.stdin.write('\n');
      }
      return t-received<=2500 ? last : null;
    },
    close
  };
}

function sampler(base, packaged, deliver, deps={}) {
  const system=deps.system||os;
  const newReader=deps.reader||gpuReader;
  let timer, previous, gpu;
  function tick() {
    const current=cpuSnapshot(system.cpus());
    const data=usage(previous,current,system.totalmem(),system.freemem());
    previous=current;
    data.gpu=gpu?.read()??null;
    deliver(data);
  }
  function stop() {
    if (timer) clearInterval(timer);
    timer=null;
    gpu?.close();
    gpu=null;
  }
  return {
    start() {
      if (timer) return;
      previous=cpuSnapshot(system.cpus());
      if (system.platform()==='win32') gpu=newReader(path.join(base,packaged?'':'build','krigalith-gpu.exe'));
      // Prime CPU deltas and GPU query without pretending an initial rate is zero.
      deliver({...usage(previous,previous,system.totalmem(),system.freemem()),gpu:null});
      timer=setInterval(tick,1000);
    },
    stop
  };
}
module.exports={cpuSnapshot,usage,gpuReader,sampler};
