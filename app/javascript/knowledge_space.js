// Offline perspective renderer. Coordinates are real XYZ world positions.
// No fetches, WebGL driver or changes to the curriculum are required.
(function () {
  "use strict";
  const origin={x:0,y:0,z:0};
  const clamp=(n,lo,hi)=>Math.min(hi,Math.max(lo,n));
  const fields=["x","y","z"];
  const regions={
    MATH:{center:[-150,0,-18],extent:[177,175,144]},
    READ:{center:[159,-105,-40],extent:[127,80,108]},
    CT:{center:[164,99,24],extent:[123,78,100]}
  };

  // Separate subjects, attract linked concepts, and use the school year
  // as a weak depth constraint. Stable initial positions avoid layout jumps.
  function layout3D(graph) {
    const positions=new Map();
    for(const [subject,{center,extent}] of Object.entries(regions)){
      const points=graph.ordered.filter(n=>n.matiere===subject).map((n,i)=>{
        const a=i*2.39996, z=Math.sin((i+1)*1.646);
        const grade=["CI","CP2","CE1","CE2","CM1","CM2"].indexOf(n.classe);
        const r=95*Math.sqrt(1-z*z);
        return {id:n.id,grade:(grade-2.5)*32,x:Math.cos(a)*r,y:Math.sin(a)*r,z:z*95,vx:0,vy:0,vz:0};
      });
      if(!points.length)continue;
      const lookup=new Map(points.map(p=>[p.id,p]));
      const links=graph.edges.filter(e=>e.kind==="prerequis"&&lookup.has(e.from)&&lookup.has(e.to))
        .map(e=>[lookup.get(e.from),lookup.get(e.to)]);
      const force=(p,q,dx,dy,dz,k)=>{
        p.vx+=dx*k;p.vy+=dy*k;p.vz+=dz*k;
        q.vx-=dx*k;q.vy-=dy*k;q.vz-=dz*k;
      };
      for(let step=0;step<135;step++){
        for(let i=0;i<points.length;i++){
          const p=points[i];
          p.vx-=p.x*.018;p.vy-=p.y*.018;p.vz+=(p.grade-p.z)*.033;
          for(let j=0;j<i;j++){
            const q=points[j],x=p.x-q.x,y=p.y-q.y,z=p.z-q.z;
            const d2=x*x+y*y+0.01;
            force(p,q,x,y,z,18/d2+Math.max(0,34/Math.sqrt(d2)-1)*.27);
          }
        }
        for(const [p,q] of links){
          const x=p.x-q.x,y=p.y-q.y,z=p.z-q.z;
          force(p,q,x,y,z,-.096*Math.max(0,1-29/Math.max(1,Math.hypot(x,y,z))));
        }
        for(const p of points){
          const damp=Math.max(1,Math.hypot(p.vx,p.vy,p.vz)/(12-step*.085));
          p.x+=p.vx/damp;p.y+=p.vy/damp;p.z+=p.vz/damp;
          p.vx*=.45;p.vy*=.45;p.vz*=.45;
        }
      }
      fields.forEach((axis,k)=>{
        const values=points.map(p=>p[axis]),min=Math.min(...values),max=Math.max(...values);
        for(const p of points)p[axis]=center[k]+(min===max?0:extent[k]*(2*(p[axis]-min)/(max-min)-1));
      });
      // Keep the initial view readable while retaining the depth of each point.
      for(let step=0;step<24;step++){
        for(let i=0;i<points.length;i++)for(let j=0;j<i;j++){
          const p=points[i],q=points[j],a=1-p.z/1100,b=1-q.z/1100;
          const dx=p.x/a-q.x/b,dy=p.y/a-q.y/b;
          if(dx*dx+dy*dy>=256)continue;
          const k=(16/Math.max(.001,Math.hypot(dx,dy))-1)*.51;
          p.x+=dx*k*a;p.y+=dy*k*a;q.x-=dx*k*b;q.y-=dy*k*b;
        }
      }
      for(const {id,x,y,z} of points)positions.set(id,{x,y,z});
    }
    return positions;
  }

  function project3D(point,camera,width,height){
    const {target,yaw,pitch,zoom}=camera;
    const x=point.x-target.x,y=point.y-target.y,z=point.z-target.z;
    const cy=Math.cos(yaw),sy=Math.sin(yaw),cx=Math.cos(pitch),sx=Math.sin(pitch);
    const side=x*cy+z*sy,front=z*cy-x*sy;
    const up=y*cx-front*sx,depth=y*sx+front*cx;
    const scale=(camera.focalScale ?? Math.min(width/762,height/490))*zoom*1100/Math.max(1,1100-depth);
    return {x:width/2+side*scale,y:height/2+up*scale,depth,scale};
  }

  // Run the offline force layout once per tree snapshot. The three subject
  // clusters keep their shape across filters. At the home angle CI is in
  // front of CP2, etc. The separation pass in layout3D stays valid at yaw 0.
  function layoutVolume(nodes, relations, grades) {
    const source = layout3D({
      ordered: nodes.map(n => ({id: n.code, matiere: n.subject, classe: n.grade})),
      edges: relations.filter(r => r.type === "prerequisite")
        .map(r => ({kind: "prerequis", from: r.target, to: r.source}))
    });
    return new Map(nodes.map(n => {
      const p = source.get(n.code);
      const z = ((grades.length - 1) / 2 - grades.indexOf(n.grade)) * 54 + p.z * .13;
      const ratio = (1100 - z) / (1100 - p.z);
      return [n.code, {x: p.x * ratio, y: p.y * ratio, z}];
    }));
  }

  // Frame just the visible nodes. On a phone the long axis is vertical.
  // During rotation the scale is fixed so depth changes remain perceptible.
  function frameVolume(volume, nodes, width, height) {
    const portrait = width < height;
    const world = new Map(nodes.map(n => {
      const p = volume.get(n.code);
      return [n.code, portrait ? {x: -p.y, y: p.x, z: p.z} : p];
    }));
    const camera = { target: {...origin}, zoom: 1, focalScale: 1, yaw: 0, pitch: 0 };
    if (world.size) {
      for (const axis of fields) {
        const values = Array.from(world.values(), p => p[axis]);
        camera.target[axis] = (Math.min(...values) + Math.max(...values)) / 2;
      }
      let dx = 1, dy = 1;
      for (const p of world.values()) {
        const q = project3D(p, camera, 0, 0);
        dx = Math.max(dx, Math.abs(q.x));
        dy = Math.max(dy, Math.abs(q.y));
      }
      camera.focalScale = clamp(Math.min((width - 46) / (2 * dx), (height - 64) / (2 * dy)), .1, 2);
    }
    return {world, camera, width, height};
  }

  function projectVolume(scene, yaw, pitch) {
    const {world, camera, width, height} = scene;
    const view = {...camera, yaw, pitch};
    const positions = new Map();
    for (const [code, coord] of world) {
      const p = project3D(coord, view, width, height);
      const radius = clamp(4.8 * Math.pow(p.scale, .82) * (1 + p.depth / 840), 2.1, 11);
      positions.set(code, {...p, radius, opacity: clamp(.87 + p.depth / 830, .48, 1)});
    }
    return positions;
  }

  // A deterministic SVG layout for the V2 catalogue. The portable 3D viewer
  // remains independent. On phones the school years run down the page.
  function layoutBands(nodes, grades, subjects, width, height) {
    const portrait = width < 585;
    const top = 33, left = portrait ? 39 : 66;
    const columns = portrait ? subjects : grades;
    const rows = portrait ? grades : subjects;
    const cellWidth = (width - left - 5) / Math.max(1, columns.length);
    const cellHeight = (height - top - 5) / Math.max(1, rows.length);
    const bands = [], labels = [], positions = new Map();
    const groups = new Map();
    for (const node of nodes) {
      const key = node.grade + "/" + node.subject;
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(node);
    }
    columns.forEach((name, i) => {
      const x = left + i * cellWidth;
      labels.push({name, x: x + cellWidth / 2, y: 17});
      if (!portrait) bands.push({x, y: top, width: cellWidth, height: height - top - 5, grade: name});
    });
    rows.forEach((name, i) => {
      const y = top + i * cellHeight;
      labels.push({name, x: left / 2, y: y + cellHeight / 2});
      if (portrait) bands.push({x: left, y, width: width - left - 5, height: cellHeight, grade: name});
    });
    for (const group of groups.values()) {
      const {grade, subject} = group[0];
      const x = left + (columns.indexOf(portrait ? subject : grade) + 0.5) * cellWidth;
      const y = top + (rows.indexOf(portrait ? grade : subject) + 0.5) * cellHeight;
      const n = group.length;
      const cols = Math.min(n, Math.max(1, Math.round(Math.sqrt(n * cellWidth / cellHeight))));
      const lines = Math.ceil(n / cols);
      const dx = Math.min(78, cellWidth / (cols + 0.9));
      const dy = Math.min(55, cellHeight / (lines + 1.1));
      const spacing = Math.min(dx, dy);
      const radius = clamp(spacing * 0.29, 1.7, 10);
      // Reserve a line between rows, even when zoom reveals labels on a dense map.
      const fullCode = dx >= 70;
      const fontSize = Math.min(spacing >= 32 ? 10 : 6, dy * 0.26, dx / (fullCode ? 7 : 2.5));
      const labelY = Math.min(dy / 2, radius + fontSize + 3);
      group.forEach((node, index) => {
        const line = Math.floor(index / cols), col = index % cols;
        const length = Math.min(cols, n - line * cols);
        const stagger = cols > 1 && lines > 1 ? (line % 2 ? 0.18 : -0.18) : 0;
        positions.set(node.code, {x: x + (col - (length - 1) / 2 + stagger) * dx,
          y: y + (line - (lines - 1) / 2) * dy, radius, spacing, fullCode, fontSize, labelY});
      });
    }
    return {bands, labels, positions};
  }

  const geometry = {layout3D, project3D, layoutBands, layoutVolume, frameVolume, projectVolume};
  if(typeof module!=="undefined"&&module.exports)module.exports=geometry;
  if(typeof document==="undefined")return;
  const startCamera=()=>({target:origin,yaw:0,pitch:0,zoom:1});
  const minZoom=.45,maxZoom=7;
  function sprite(color){
    const image=document.createElement("canvas");
    image.width=image.height=96;
    const ctx=image.getContext("2d");
    const halo=ctx.createRadialGradient(48,48,16,48,48,48);
    halo.addColorStop(0,color+"70");halo.addColorStop(.35,color+"20");halo.addColorStop(1,color+"00");
    ctx.fillStyle=halo;ctx.fillRect(0,0,96,96);
    const material=ctx.createRadialGradient(41,40,0,48,48,20);
    material.addColorStop(0,"#ffffff");material.addColorStop(.36,color);
    material.addColorStop(.86,color);material.addColorStop(1,"#28282b");
    ctx.beginPath();ctx.arc(48,48,20,0,2*Math.PI);ctx.fillStyle=material;ctx.fill();
    return image;
  }
  function create({root,canvas,nodes,colors,subjects,edgeColor,dash,choose}){
    const ctx=canvas.getContext("2d");
    const sprites=Object.fromEntries(Object.keys(colors).map(s=>[s,sprite(colors[s])]));
    const $=s=>root.querySelector(s);
    const hint=$(".km-hint"), focusButton=$("[data-action=aim]"), isolateButton=$("[data-action=isolate]");
    const tip=$(".km-tip");
    const pointers=new Map();
    let camera=startCamera(),frame=0,flight=null,visible=false,isolated=false;
    let active,graph,positions,links=[],neighbours=new Set(),around=new Map(),hover=null;
    let width=0,height=0,pixelRatio=1,drawn=[],captions=[];
    let moved=false,span=0;
    const reduced=window.matchMedia("(prefers-reduced-motion: reduce)");

    // Place only the incoming and outgoing links on two half spheres in
    // isolation mode. Incoming links start on the left in the home view.
    function neighbourhood(){
      const points=new Map([[active,origin]]);
      for(const side of [-1,1]){
        const items=links.filter(e=>side===-1?e.to===active:e.from===active);
        items.forEach((e,i)=>{
          const angle=items.length===1?0:((i+.5)/items.length-.5)*Math.PI*.92;
          const d=items.length>5&&i%2===0?1.16:1;
          const p={x:side*d*(122+122*Math.cos(angle)),y:174*Math.sin(angle),z:61*Math.sin(i*2.4+side)};
          points.set(side===-1?e.from:e.to,p);
        });
      }
      return points;
    }
    function updateSize(){
      if(!visible)return;
      width=canvas.clientWidth;height=canvas.clientHeight;
      pixelRatio=Math.min(2,window.devicePixelRatio||1);
      canvas.width=Math.round(width*pixelRatio);canvas.height=Math.round(height*pixelRatio);
      ctx.setTransform(pixelRatio,0,0,pixelRatio,0,0);
      request();
    }
    const resize=new ResizeObserver(updateSize);
    function request(){
      if(visible&&!frame)frame=requestAnimationFrame(paint);
    }
    function stop(){
      flight=null;hover=null;tip.hidden=true;
    }
    function go(next){
      stop();
      if(reduced.matches)camera=next;
      else flight={from:camera,to:next,time:performance.now()};
      request();
    }
    function advance(now){
      const t=clamp((now-flight.time)/440,0,1),k=t*t*(3-2*t);
      const {from,to}=flight;
      const mix=(a,b)=>a+(b-a)*k;
      const target={};
      for(const f of fields)target[f]=mix(from.target[f],to.target[f]);
      camera={target,yaw:mix(from.yaw,to.yaw),pitch:mix(from.pitch,to.pitch),zoom:mix(from.zoom,to.zoom)};
      if(t>=1)flight=null;
      else request();
    }
    function aim(){
      const target=isolated?origin:positions.get(active);
      go({...camera,target,zoom:isolated?1:Math.max(2.1,Math.min(camera.zoom,4))});
    }
    function home(){
      stop();isolated=false;camera=startCamera();request();
    }
    function magnify(factor){
      if(flight)camera=flight.to;
      stop();camera={...camera,zoom:clamp(camera.zoom*factor,minZoom,maxZoom)};request();
    }
    function rotate(dx,dy){
      if(flight)camera=flight.to;
      stop();camera={...camera,yaw:camera.yaw+dx,pitch:clamp(camera.pitch-dy,-1.55,1.55)};request();
    }
    function sync(id,scope,focus){
      const change=active!==undefined&&active!==id;
      const reset=graph!==scope;
      if(reset){
        graph=scope;
        positions=layout3D(graph);
        links=graph.edges;
        drawn=[];captions=[];
        home();
      }
      active=id;
      neighbours=new Set(links.filter(e=>e.to===id||e.from===id).map(e=>e.from===id?e.to:e.from));
      around=neighbourhood();
      if(!visible){
        visible=true;
        resize.observe(canvas);
        updateSize();
      }
      if(isolated&&change){stop();camera=startCamera();}
      else if((change&&!reset)||focus)aim();
      request();
    }
    function hide(){
      if(!visible)return;
      if(flight)camera=flight.to;
      visible=false;resize.disconnect();pointers.clear();stop();
      if(frame)cancelAnimationFrame(frame);
      frame=0;
    }
    function act(name){
      if(name==="plus"||name==="minus")magnify(name==="plus"?1.28:1/1.28);
      if(name==="fit")home();
      if(name==="aim")aim();
      if(name==="isolate"){
        isolated=!isolated;stop();camera=startCamera();
        request();
      }
    }
    function line(x1,y1,x2,y2){
      ctx.beginPath();ctx.moveTo(x1,y1);ctx.lineTo(x2,y2);ctx.stroke();
    }
    function circle(x,y,r){
      ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);
    }
    function paint(now){
      frame=0;
      if(!visible||!width||!height)return;
      if(flight)advance(now);
      ctx.clearRect(0,0,width,height);
      const coords=isolated?around:positions;
      const focused=camera.target!==origin||isolated;
      const projected=new Map();
      let linkCount=0;
      for(const [id,world] of coords){
        const p=project3D(world,camera,width,height);
        const hot=active===id||neighbours.has(id);
        const prio=id===active?4:id===hover?3:hot?2:0;
        const degree=graph.adjacent.get(id).length;
        const size=clamp(Math.sqrt(p.scale)*1.1*(1+p.depth/740),.6,2);
        const r=clamp((3.6+Math.min(10,degree)*.31)*size,2,13);
        const radius=active===id?(isolated?16:12):isolated?10:prio?Math.max(6,r+1.8):r;
        const fade=clamp(.7+p.depth/555,.32,1);
        const opacity=prio?1:focused ? .24 *fade:fade;
        projected.set(id,{...p,id,prio,r:radius,opacity,subject:nodes[id].matiere});
      }
      const ordered=[...projected.values()].sort((a,b)=>a.prio-b.prio||a.depth-b.depth);
      for(const pass of [false,true]) {
        for(const e of links){
          const hot=e.from===active||e.to===active;
          if(pass!==hot||isolated&&!hot)continue;
          const a=projected.get(e.from),b=projected.get(e.to);
          linkCount++;
          if(!a||!b)continue;
          const d=Math.hypot(b.x-a.x,b.y-a.y);
          if(d<a.r+b.r+2)continue;
          const x=(b.x-a.x)/d,y=(b.y-a.y)/d;
          const margin=b.r+(e.to===active?7:3);
          const tx=b.x-x*margin,ty=b.y-y*margin;
          ctx.globalAlpha=hot ? .97 :(e.kind==="prerequis" ? .20 :.4)*Math.min(a.opacity,b.opacity);
          ctx.strokeStyle=edgeColor[e.kind];
          ctx.lineWidth=hot?2:1;
          ctx.setLineDash(dash[e.kind]?dash[e.kind].split(" ").map(Number):[]);
          line(a.x+x*a.r,a.y+y*a.r,tx,ty);
          if(hot&&d>a.r+margin+7){
            ctx.beginPath();ctx.moveTo(tx,ty);
            ctx.lineTo(tx-8*x+4*y,ty-8*y-4*x);ctx.lineTo(tx-8*x-4*y,ty-8*y+4*x);
            ctx.fillStyle=ctx.strokeStyle;ctx.fill();
          }
        }
        ctx.setLineDash([]);
        for(const p of ordered){
          if((p.prio>=2)!==pass)continue;
          if(p.x< -20||p.x>width+20||p.y< -20||p.y>height+20)continue;
          const size=p.r*4.8;
          ctx.globalAlpha=p.opacity;
          ctx.drawImage(sprites[p.subject],p.x-size/2,p.y-size/2,size,size);
          if(p.prio){
            const current=p.id===active;
            const ring=p.r+(current?5:2.5);
            ctx.strokeStyle=current||hover===p.id?"#fff":colors[p.subject];
            ctx.lineWidth=current?2:1.25;
            circle(p.x,p.y,ring);ctx.stroke();
            if(current){
              ctx.globalAlpha=.34;circle(p.x,p.y,ring+5);ctx.stroke();
            }
          }
        }
      }
      ctx.globalAlpha=1;
      drawn=ordered.reverse();
      captions=[];
      const wide=width>=540;
      // Keep a border clear for controls. For a neighbour outside the camera,
      // put a clickable code on its outgoing ray at the edge of the viewport.
      const topGap=width<=610?34:55, bottomGap=width<=610?50:42;
      const centre=projected.get(active);
      const byImportance=drawn.filter(p=>p.id===active||neighbours.has(p.id));
      byImportance.sort((a,b)=>Number(b.id===active)-Number(a.id===active)||a.id.localeCompare(b.id));
      for(const p of byImportance){
        const important=p.id===active;
        if(!wide&&!focused&&!important)continue;
        const onScreen=p.x>5&&p.x<width-5&&p.y>topGap-4&&p.y<height-bottomGap+4;
        if(!onScreen&&!important&&!focused)continue;
        const codeFont='750 '+(important?13:11)+'px "Nunito",system-ui,sans-serif';
        const titleFont='600 12px "Nunito",system-ui,sans-serif';
        ctx.font=codeFont;
        const codeWidth=ctx.measureText(p.id).width+16;
        const lines=[];
        if(isolated&&onScreen&&wide){
          ctx.font=titleFont;
          const words=nodes[p.id].title.split(" ");
          const maxWidth=Math.min(195,width*.235);
          for(const word of words){
            const row=lines.at(-1);
            if(!row||ctx.measureText(row+" "+word).width>maxWidth)lines.push(word);
            else lines[lines.length-1]+=" "+word;
          }
          if(lines.length>3)lines.splice(2,lines.length-2,lines[2]+"…");
        }
        const tryLabel=rows=>{
          ctx.font=titleFont;
          const w=Math.max(codeWidth,...rows.map(t=>ctx.measureText(t).width+18));
          const h=(important?25:21)+15*rows.length;
          const dx=w/2,dy=h/2,margin=important?26:p.r+8;
          const candidates=[[0,-dy-margin],[0,dy+margin],[dx+margin,0],[-dx-margin,0],
            [dx+margin,-dy-margin],[dx+margin,dy+margin],[-dx-margin,dy+margin],[-dx-margin,-dy-margin]];
          if(isolated&&onScreen&&rows.length){
            if(important){
              // Keep the arrowheads around the centre clear.
              candidates.unshift([0,-Math.min(124,height*.23)],[0,Math.min(124,height*.23)]);
            }else{
              const side=Math.sign(p.x-centre.x)||1,up=Math.sign(p.y-centre.y)||1;
              candidates.unshift([side*(dx+margin),0],[0,up*(dy+margin)],[side*(dx+margin),up*(dy+margin)]);
            }
          }
          if(!onScreen){
            const cx=important?width/2:centre.x,cy=important?height/2:centre.y;
            const vx=p.x-cx,vy=p.y-cy;
            const fraction=Math.min(1,vx?((vx>0?width-dx-8:dx+8)-cx)/vx:1,
              vy?((vy>0?height-dy-bottomGap:topGap+dy)-cy)/vy:1);
            candidates.unshift([cx+fraction*vx-p.x,cy+fraction*vy-p.y]);
          }
          for(const [ox,oy] of candidates){
            const left=clamp(p.x+ox-dx,7,width-w-7),top=clamp(p.y+oy-dy,topGap,height-h-bottomGap);
            if(captions.some(b=>left<b.left+b.w+4&&left+w+4>b.left&&top<b.top+b.h+4&&top+h+4>b.top))continue;
            if(byImportance.some(q=>q.x+q.r+2>left&&q.x-q.r-2<left+w&&q.y+q.r+2>top&&q.y-q.r-2<top+h))continue;
            const x=left+dx,y=top+dy;
            ctx.strokeStyle=important?"#fff":colors[p.subject];
            ctx.lineWidth=1;
            const dist=Math.hypot(x-p.x,y-p.y);
            if(onScreen&&dist>p.r+8){
              ctx.globalAlpha=.55;
              line(p.x+(x-p.x)*(p.r+5)/dist,p.y+(y-p.y)*(p.r+5)/dist,x,y);
              ctx.globalAlpha=1;
            }
            ctx.beginPath();ctx.roundRect(left,top,w,h,6);
            ctx.fillStyle=important?colors[p.subject]:"#101012fa";ctx.fill();ctx.stroke();
            ctx.textAlign="center";ctx.textBaseline="middle";ctx.font=codeFont;
            ctx.fillStyle=important?"#0c0d11":rows.length?colors[p.subject]:"white";
            ctx.fillText(p.id,x,top+(important?13:11));
            ctx.font=titleFont;ctx.fillStyle=important?"#0c0d11":"#f6f6f6";
            rows.forEach((t,i)=>ctx.fillText(t,x,top+(important?29:26)+i*15));
            captions.push({left,top,w,h,id:p.id});
            return true;
          }
          return false;
        };
        if(!tryLabel(lines)&&lines.length)tryLabel([]);
      }
      $(".km-stats").textContent=projected.size+" notion"+(projected.size===1?"":"s")+" · "+linkCount+" lien"+(linkCount===1?"":"s");
      $("[data-action=plus]").disabled=camera.zoom>=maxZoom;
      $("[data-action=minus]").disabled=camera.zoom<=minZoom;
      isolateButton.setAttribute("aria-pressed",String(isolated));
      const label=isolated?"Tout le réseau":"Isoler les liens";
      if(isolateButton.textContent!==label)isolateButton.textContent=label;
      focusButton.disabled=isolated;
      hint.textContent=Math.round(camera.zoom*100)+" %";
      canvas.setAttribute("aria-label","Réseau 3D · "+active+" · "+nodes[active].title+
        ". Flèches pour tourner, + ou − pour zoomer, Entrée pour centrer, Échap pour revenir à la vue générale.");
    }

    function hit(x,y,touch=false){
      const box=captions.find(b=>x>=b.left&&x<=b.left+b.w&&y>=b.top&&y<=b.top+b.h);
      if(box)return box.id;
      let d=Infinity,hit=null;
      for(const p of drawn){
        const r=Math.hypot(p.x-x,p.y-y);
        if(r<d&&r<=Math.max(touch?15:8,p.r+2)){hit=p.id;d=r;}
      }
      return hit;
    }
    function inspect(x,y){
      const id=hit(x,y);
      if(hover===id)return;
      hover=id;request();
      canvas.style.cursor=id?"pointer":"grab";
      tip.hidden=!id;
      if(!id)return;
      const head=document.createElement("strong");
      head.style.color=colors[nodes[id].matiere];
      head.textContent=id+" · "+subjects[nodes[id].matiere];
      tip.replaceChildren(head,document.createTextNode(nodes[id].title));
      tip.style.left=clamp(x-tip.offsetWidth/2,4,width-tip.offsetWidth-4)+"px";
      tip.style.top=(y<tip.offsetHeight+24?y+20:y-tip.offsetHeight-16)+"px";
    }
    function pointer(e){
      const b=canvas.getBoundingClientRect();
      return {x:e.clientX-b.left,y:e.clientY-b.top};
    }
    function distance(){
      const [a,b]=pointers.values();
      return Math.hypot(a.x-b.x,a.y-b.y);
    }
    canvas.onpointerdown=e=>{
      if(e.button!==0||pointers.size>=2)return;
      if(flight)camera=flight.to;
      stop();
      canvas.setPointerCapture(e.pointerId);
      pointers.set(e.pointerId,pointer(e));
      moved=pointers.size>1;span=moved?distance():0;
      canvas.style.cursor="grabbing";
    };
    canvas.onpointermove=e=>{
      const {x,y}=pointer(e), prev=pointers.get(e.pointerId);
      if(!prev){
        if(!pointers.size&&e.pointerType!=="touch"&&!flight)inspect(x,y);
        return;
      }
      const dx=x-prev.x,dy=y-prev.y;
      if(!moved&&Math.hypot(dx,dy)<4)return;
      moved=true;
      pointers.set(e.pointerId,{x,y});
      if(pointers.size===2){
        const next=distance();
        if(span>2&&next>2)magnify(next/span);
        span=next;
      }else rotate(dx*.009,dy*.009);
    };
    canvas.onpointerup=e=>{
      if(!pointers.delete(e.pointerId))return;
      canvas.style.cursor="grab";
      if(moved||pointers.size)return;
      const {x,y}=pointer(e),id=hit(x,y,e.pointerType==="touch");
      if(id===active)aim();
      else if(id)choose(id);
      else request();
    };
    canvas.onpointercancel=canvas.onlostpointercapture=e=>{pointers.delete(e.pointerId);moved=true;};
    canvas.onpointerleave=()=>{hover=null;tip.hidden=true;request();};
    canvas.onwheel=e=>{
      if(e.metaKey||!e.deltaY)return;
      e.preventDefault();
      magnify(Math.exp(-clamp(e.deltaY*(e.deltaMode?16:1),-120,120)*(e.ctrlKey ? .012 :.0025)));
    };
    canvas.onkeydown=e=>{
      const rotations={ArrowLeft:[-.18,0],ArrowRight:[.18,0],ArrowUp:[0,-.18],ArrowDown:[0,.18]};
      if(rotations[e.key])rotate(...rotations[e.key]);
      else if(e.key==="+"||e.key==="=")act("plus");
      else if(e.key==="-")act("minus");
      else if(e.key==="Enter")aim();
      else if(e.key==="Home")home();
      else return;
      e.preventDefault();
    };
    return {sync,hide,act};
  }
  window.MekalioSpace={create, ...geometry};
})();
