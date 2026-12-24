// Sandboxed document. The parent sends one coloured horizontal grid through
// a private channel. Neither the key nor the elevation response leaves this frame for R.
(() => {
  'use strict';
  const $=id=>document.getElementById(id);
  let data,overlay,map,request=0,port;
  const note=text=>{$('note').textContent=text;};
  const fit=()=>{
    const bounds=new google.maps.LatLngBounds();
    data.lon.forEach((lng,i)=>bounds.extend({lat:data.lat[i],lng}));
    map.fitBounds(bounds,30);
  };
  window.addEventListener('message',e=>{
    if(port || e.source!==parent || e.data!=='krigalith-grid' || !e.ports[0])return;
    port=e.ports[0];
    port.onmessage=({data:d})=>{
      data=d;
      $('caption').textContent='Plan overlay  /  '+data.caption;
      if(!map) $('load').disabled=false;
      else overlay.draw();
    };
  });
  window.gm_authFailure=()=>note('Google Maps denied access. Check key restrictions, APIs and billing. Close and reopen to try again.');
  window.startGround=async ()=>{
    try {
    const [{Map,InfoWindow,OverlayView},{ElevationService}]=await Promise.all([
      google.maps.importLibrary('maps'),google.maps.importLibrary('elevation')]);
    $('map').hidden=false;
    for (const node of document.querySelectorAll('label,input,#load'))node.hidden=true;
    $('home').hidden=false;$('home').onclick=fit;
    map=new Map($('map'),{mapTypeId:'terrain',fullscreenControl:true,streetViewControl:false,clickableIcons:false});
    fit();
    const elevation=new ElevationService();
    const info=new InfoWindow();
    note('Click a point to check ground elevation with Google Maps.');
    map.addListener('click',async e=>{
      const id=++request;
      note('Checking one location…');
      try {
        const {results}=await elevation.getElevationForLocations({locations:[e.latLng]});
        if(id!==request)return;
        if(!results?.length || !Number.isFinite(results[0].elevation))throw Error('No result');
        const r=results[0];
        const value='Google ground elevation '+r.elevation.toFixed(1)+' m'+
          (Number.isFinite(r.resolution)?' · resolution '+r.resolution.toFixed(1)+' m':'');
        info.setContent(value);info.setPosition(e.latLng);info.open({map});note('Click another point for a new check.');
      } catch(error){if(id===request)note('No elevation returned. Check Elevation API access and quota.');}
    });
    class Layer extends OverlayView {
      onAdd(){
        this.canvas=document.createElement('canvas');
        Object.assign(this.canvas.style,{position:'absolute',pointerEvents:'none',opacity:'.74'});
        this.getPanes().overlayLayer.append(this.canvas);
      }
      draw(){
        if(!this.canvas || !data)return;
        const pr=this.getProjection(),centre=pr.fromLatLngToDivPixel(map.getCenter());
        const w=this.canvas.width=map.getDiv().offsetWidth,h=this.canvas.height=map.getDiv().offsetHeight;
        const left=centre.x-w/2,top=centre.y-h/2;
        this.canvas.style.left=left+'px';this.canvas.style.top=top+'px';
        const ctx=this.canvas.getContext('2d'), n=data.n;
        const points=data.lon.map((lng,i)=>pr.fromLatLngToDivPixel(new google.maps.LatLng(data.lat[i],lng)));
        data.colors.forEach((c,i)=>{
          if(!c)return;
          const p=points[i],a=points[i%n===n-1?i-1:i+1],b=points[i>=n*(n-1)?i-n:i+n];
          ctx.fillStyle=c;ctx.beginPath();
          for(const [u,v] of [[-1,-1],[1,-1],[1,1],[-1,1]])
            ctx.lineTo(p.x-left+.5*(u*(a.x-p.x)+v*(b.x-p.x)),p.y-top+.5*(u*(a.y-p.y)+v*(b.y-p.y)));
          ctx.closePath();ctx.fill();
        });
      }
      onRemove(){this.canvas?.remove();this.canvas=null;}
    }
    overlay=new Layer();overlay.setMap(map);
    } catch(error){note('Google Maps could not initialise. Check your APIs and key restrictions, then close and reopen this view.');}
  };
  $('load').onclick=()=>{
    const key=$('key').value.trim();
    if(!key){note('Enter a Maps JavaScript API key to connect.');return;}
    $('key').value='';$('load').disabled=true;note('Loading Google Maps…');
    const url=new URL('https://maps.googleapis.com/maps/api/js');
    url.search=new URLSearchParams({key,callback:'startGround',loading:'async',v:'quarterly'});
    const script=document.createElement('script');
    script.async=true;script.src=url.href;
    script.onerror=()=>{note('Could not load Google Maps. Check internet access and retry.');$('load').disabled=false;};
    document.head.append(script);
  };
})();
