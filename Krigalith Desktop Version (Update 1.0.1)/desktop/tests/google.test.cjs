'use strict';
// Exercise the optional frame without an API key, real requests, or Google content.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const path=require('node:path');
test('Google view draws a masked overlay and requests a single elevation only on click',async()=>{
  const nodes={},listeners={},parent={};
  let clicks=0,drawn=0,content,script;
  const node=id=>nodes[id]??={id,value:'',style:{},offsetWidth:520,offsetHeight:320};
  const ctx={beginPath(){},lineTo(){},closePath(){},fill(){drawn++}};
  const document={getElementById:node,querySelectorAll:()=>[],createElement:()=>({style:{},getContext:()=>ctx}),head:{append:x=>{script=x;}}};
  class Map {
    constructor(div){this.div=div;}
    fitBounds(){}
    getCenter(){return {lat:4,lng:5};}
    getDiv(){return this.div;}
    addListener(name,listener){listeners[name]=listener;}
  }
  class OverlayView {
    setMap(map){this.onAdd();this.draw();}
    getProjection(){return {fromLatLngToDivPixel:v=>({x:v.lng,y:v.lat})};}
    getPanes(){return {overlayLayer:{append(){}}};}
  }
  class InfoWindow { setContent(s){content=s;}setPosition(){}open(){} }
  class ElevationService {
    async getElevationForLocations({locations}){
      assert.equal(locations.length,1);clicks++;
      if(clicks>1)throw Error('fixture quota');
      return {results:[{elevation:255.6,resolution:32}]};
    }
  }
  const google={maps:{
    importLibrary:async name=>name==='maps'?{Map,InfoWindow,OverlayView}:{ElevationService},
    LatLngBounds:class{extend(){}},LatLng:class{constructor(lat,lng){this.lat=lat;this.lng=lng;}}
  }};
  const window={addEventListener:(name,cb)=>listeners[name]=cb};
  const ports=[{}];
  vm.runInNewContext(fs.readFileSync(path.join(__dirname,'../../app/www/ground.js'),'utf8'),
    {window,document,parent,google,URL,URLSearchParams});
  listeners.message({data:'krigalith-grid',source:parent,ports});
  const data={n:2,lon:[5,6,5,6],lat:[4,4,5,5],colors:['red','blue',null,'blue'],caption:'test level'};
  ports[0].onmessage({data});
  node('load').onclick();
  assert.equal(script,undefined);
  node('key').value='example-only';node('load').onclick();
  assert.equal(new URL(script.src).hostname,'maps.googleapis.com');
  assert.equal(node('key').value,'');
  await window.startGround();
  assert.equal(drawn,3);assert.equal(clicks,0);
  ports[0].onmessage({data});assert.equal(drawn,6);assert.equal(clicks,0);
  await listeners.click({latLng:{lat:4,lng:5}});assert.equal(clicks,1);assert.match(content,/255.6 m/);
  await listeners.click({latLng:{lat:4,lng:5}});assert.match(node('note').textContent,/No elevation/);
});
