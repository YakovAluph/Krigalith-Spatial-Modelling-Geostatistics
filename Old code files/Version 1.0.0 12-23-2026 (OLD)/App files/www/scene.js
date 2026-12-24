import * as T from './three/three.module.min.js';
import {OrbitControls} from './three/OrbitControls.js';

export function createView({stage,canvas,d,state,visible,inspect,color,height,metres}) {
  const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:true});
  renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,2));
  const scene=new T.Scene(), camera=new T.PerspectiveCamera(34,1,0.01,1000);
  const orbit=new OrbitControls(camera,canvas);
  orbit.minDistance=0.08;orbit.maxDistance=80;orbit.enableDamping=false;
  const n=d.n,N=n*n,L=d.levels.length;
  const mid=a=>(a[0]+a.at(-1))/2;
  const cx=mid(d.x),cy=mid(d.y);
  let zmin=Infinity,zmax=-Infinity;
  for(let j=0;j<N;j++) if(d.mask[j]){
    zmin=Math.min(zmin,d.terrain==='sea'?Infinity:d.ground[j],height(j));
    zmax=Math.max(zmax,d.terrain==='sea'?-Infinity:d.ground[j],height((L-1)*N+j));
  }
  for(const v of d.obs.z) {zmin=Math.min(zmin,v);zmax=Math.max(zmax,v);}
  const cz=(zmax+zmin)/2;
  let scale=1,labels=[],surface,pointSet,ids,hoverPoint,raf=0;
  const objects=new T.Group();
  scene.add(objects);
  const vec=(x,y,z)=>new T.Vector3((x-cx)*scale,(z-cz)*scale*state.stretch,-(y-cy)*scale);
  const at=(i,z=height(i))=>vec(d.x[i%n],d.y[Math.floor((i%N)/n)],z);
  function render(){
    if(raf)return;
    raf=requestAnimationFrame(()=>{
      raf=0;
      renderer.render(scene,camera);
      for(const {p,node} of labels) {
        const v=p.clone().project(camera);
        node.hidden=Math.abs(v.x)>.91 || Math.abs(v.y)>.86 || v.z>1;
        node.style.left=(v.x+1)*50+'%';node.style.top=(1-v.y)*50+'%';
      }
    });
  }
  function resize(){
    const w=stage.clientWidth,h=stage.clientHeight;
    if(!w||!h)return;
    renderer.setSize(w,h,false); camera.aspect=w/h;camera.updateProjectionMatrix();render();
  }
  const watcher=new ResizeObserver(resize);watcher.observe(stage);resize();
  orbit.addEventListener('change',render);
  function home() {
    orbit.target.set(0,0,0);
    camera.position.set(1.48,1.28,2.22).normalize().multiplyScalar(2.22/Math.min(1,camera.aspect));
    orbit.update();render();
  }
  function label(p,text){
    const node=document.createElement('span');node.className='v3-axes';node.textContent=text;
    stage.append(node);labels.push({p,node});
  }
  function clear(){
    for(const {node} of labels)node.remove();
    labels=[];
    for(const obj of [...objects.children]) {
      obj.geometry.dispose();obj.material.dispose();objects.remove(obj);
    }
    pointSet=surface=hoverPoint=null;
  }
  function frame(){
    const x0=d.x[0],x1=d.x.at(-1),y0=d.y[0],y1=d.y.at(-1);
    const coords=[];
    for(let k=0;k<=5;k++){
      const y=y0+(y1-y0)*k/5,x=x0+(x1-x0)*k/5;
      coords.push(vec(x0,y,zmin),vec(x1,y,zmin),vec(x,y0,zmin),vec(x,y1,zmin));
    }
    for(const x of [x0,x1])for(const y of [y0,y1])coords.push(vec(x,y,zmin),vec(x,y,zmax));
    coords.push(vec(x0,y1,zmax),vec(x1,y1,zmax),vec(x0,y0,zmax),vec(x0,y1,zmax));
    objects.add(new T.LineSegments(new T.BufferGeometry().setFromPoints(coords),
      new T.LineBasicMaterial({color:0x87bad2,transparent:true,opacity:.35})));
    label(vec(x1,y0,zmin),'E  '+metres(x1-x0));
    label(vec(x0,y1,zmin),'N  '+metres(y1-y0));
    label(vec(x0,y0,zmax),metres(zmax)+(d.terrain==='local'?'':' MSL'));
    if ((zmax-zmin)*state.stretch*scale>.13) label(vec(x0,y0,zmin),metres(zmin));
  }
  function sheet(terrain){
    const positions=[],colors=[],indices=[],valid=[],source=[];
    const horizontal=terrain||state.mode==='layer';
    for(let b=0;b<(horizontal?n:L);b++) for(let a=0;a<n;a++){
      const j=b*n+a;
      const i=terrain?j:horizontal?state.layer*N+j:b*N+(state.mode==='ew'?state.ew*n+a:a*n+state.ns);
      const ok=terrain?d.mask[j]:visible(i);
      valid.push(ok);source.push(i);
      const p=ok?at(i,terrain?d.ground[i]:height(i)):new T.Vector3();
      positions.push(p.x,p.y,p.z);
      if(!terrain) {
        const c=ok?new T.Color('rgb('+color(i).join(',')+')'):new T.Color();
        colors.push(c.r,c.g,c.b);
      }
      if(a&&b) {
        if(valid[j]&&valid[j-1]&&valid[j-n])indices.push(j,j-1,j-n);
        if(valid[j-1]&&valid[j-n-1]&&valid[j-n])indices.push(j-1,j-n-1,j-n);
      }
    }
    const geometry=new T.BufferGeometry();
    geometry.setAttribute('position',new T.Float32BufferAttribute(positions,3));geometry.setIndex(indices);
    if(!terrain)geometry.setAttribute('color',new T.Float32BufferAttribute(colors,3));
    const mesh=new T.Mesh(geometry,new T.MeshBasicMaterial(terrain?
      {color:0x94d2c4,transparent:true,opacity:.18,depthWrite:false,side:T.DoubleSide}:
      {vertexColors:true,side:T.DoubleSide,polygonOffset:true,polygonOffsetFactor:1,polygonOffsetUnits:1}));
    objects.add(mesh);
    if(terrain) {
      const wire=new T.LineSegments(new T.WireframeGeometry(geometry),
        new T.LineBasicMaterial({color:0xa2f1dd,transparent:true,opacity:n>60?.10:.22,depthWrite:false}));
      objects.add(wire);
    } else {surface=mesh;mesh.userData.ids=source;}
  }
  function draw() {
    clear();
    scale=1/Math.max(d.x.at(-1)-d.x[0],d.y.at(-1)-d.y[0],(zmax-zmin)*state.stretch);
    frame();
    if(state.ground && !(state.mode==='layer' && !d.absolute && Math.abs(d.levels[state.layer])<1e-6))sheet(true);
    if(state.mode!=='cloud')sheet(false);
    const isCloud=state.mode==='cloud';
    const size=isCloud?d.count:Math.max(n*n,n*L);
    const coords=new Float32Array(size*3),colors=new Float32Array(size*3),c=new T.Color();
    ids=new Uint32Array(size);
    let count=0;
    const first=state.mode==='layer'?state.layer*N:0;
    const end=state.mode==='layer'?first+N:d.p.length;
    for(let i=first;i<end;i++) if(visible(i)) {
      const j=i%N,off=count*3;
      coords[off]=(d.x[j%n]-cx)*scale;coords[off+1]=(height(i)-cz)*scale*state.stretch;
      coords[off+2]=-(d.y[Math.floor(j/n)]-cy)*scale;
      const rgb=color(i);
      c.setRGB(rgb[0]/255,rgb[1]/255,rgb[2]/255,T.SRGBColorSpace).toArray(colors,off);
      ids[count++]=i;
    }
    const geometry=new T.BufferGeometry();
    geometry.setAttribute('position',new T.BufferAttribute(coords.subarray(0,3*count),3));
    geometry.setAttribute('color',new T.BufferAttribute(colors.subarray(0,3*count),3));
    pointSet=new T.Points(geometry,new T.PointsMaterial({vertexColors:true,
      size:isCloud?Math.min(.095,2.05/n):Math.min(.03,1.1/n),transparent:isCloud,
      depthWrite:!isCloud,opacity:isCloud?state.minimum>0?.8:Math.max(.16,Math.min(.6,1.15/Math.sqrt(L-state.cloud))):1}));
    objects.add(pointSet);
    if(state.samples) {
      const pos=d.obs.x.map((x,i)=>vec(x,d.obs.y[i],d.obs.z[i]));
      const points=new T.Points(new T.BufferGeometry().setFromPoints(pos),
        new T.PointsMaterial({color:0xffffff,size:3,sizeAttenuation:false,transparent:true,opacity:.85,depthTest:false}));
      points.renderOrder=3;objects.add(points);
    }
    hoverPoint=new T.Mesh(new T.SphereGeometry(.009,12,8),new T.MeshBasicMaterial({color:0xffffff,depthTest:false,transparent:true}));
    hoverPoint.visible=false;hoverPoint.renderOrder=5;objects.add(hoverPoint);
    render();
  }
  let down=null;
  canvas.onpointerdown=e=>{down=[e.clientX,e.clientY];};
  canvas.onclick=e=>{
    if(!down||Math.hypot(e.clientX-down[0],e.clientY-down[1])>4)return;
    const rect=canvas.getBoundingClientRect(),ray=new T.Raycaster();
    ray.params.Points.threshold=Math.min(.024,.55/n);
    ray.setFromCamera({x:(e.clientX-rect.left)/rect.width*2-1,y:1-(e.clientY-rect.top)/rect.height*2},camera);
    let id;
    if(surface) {
      const hit=ray.intersectObject(surface)[0];
      if(hit) id=[hit.face.a,hit.face.b,hit.face.c].map(k=>surface.userData.ids[k])
        .sort((a,b)=>at(a).distanceToSquared(hit.point)-at(b).distanceToSquared(hit.point))[0];
    }
    if(id==null) {
      const hit=ray.intersectObject(pointSet)[0];
      if(hit)id=ids[hit.index];
    }
    if(id!=null){inspect(id);hoverPoint.position.copy(at(id));hoverPoint.visible=true;render();}
  };
  return {draw,home,dispose:()=>{
    cancelAnimationFrame(raf);watcher.disconnect();orbit.dispose();clear();renderer.dispose();
    canvas.onpointerdown=canvas.onclick=null;
  }};
}
