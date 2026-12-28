// One offline renderer for the Rails catalogue and the portable primary-school tree.
(function () {
  "use strict";
  const grades = ["CI","CP2","CE1","CE2","CM1","CM2"];
  const subjects = { MATH: "Mathématiques", READ: "Lecture", CT: "Pensée critique" };
  const colors = { MATH: "#54caff", READ: "#ff80ad", CT: "#ffe062" };
  const kinds = { prerequis:"Prérequis", passerelle:"Passerelles", reemploi:"Réemplois" };
  const modes = { space:"3D", network:"2D", local:"Liens directs", similar:"Proximité" };
  const compare = (a,b) => grades.indexOf(a.classe)-grades.indexOf(b.classe) || a.id.localeCompare(b.id);

  // Recover the 2/1/0 matrix from direct prerequisites. The admin snapshot
  // deliberately omits transitive lists and JSONB key order is not chronological.
  function buildGraph(nodes) {
    const ordered = Object.values(nodes).sort(compare);
    const vectors = new Map(), edges = [], pending = new Set();
    const adjacent = new Map(ordered.map(n=>[n.id,[]]));
    function vector(id) {
      if (vectors.has(id)) return vectors.get(id);
      if (pending.has(id) || !nodes[id]) throw Error("Prérequis invalide "+id);
      pending.add(id);
      const row = new Map();
      for (const parent of nodes[id].prerequis) {
        for (const key of vector(parent).keys()) if (!row.has(key)) row.set(key,1);
        row.set(parent,2);
      }
      vectors.set(id,row);
      pending.delete(id);
      return row;
    }
    for (const n of ordered) {
      vector(n.id);
      function add(from,kind,usage="") {
        const link={from,to:n.id,kind,usage};
        edges.push(link);
        adjacent.get(from).push(link);
        adjacent.get(n.id).push(link);
      }
      for (const id of n.prerequis) add(id,"prerequis");
      for (const x of n.passerelles || []) add(x.id,"passerelle",x.usage);
      for (const x of n.rappels || []) add(x.id,"reemploi",x.usage);
    }
    const sums = new Map([...vectors].map(([id,v])=>[id,v.size+nodes[id].prerequis.length]));
    // Exact weighted Jaccard. Optional relations and the calendar do not
    // count as mastery. An empty row should never imply a perfect match.
    function nearest(id,limit=8,scope=null) {
      const a=vectors.get(id), out=[];
      if(!a?.size) return out;
      for(const [other,b] of vectors) {
        if(other===id || (scope&&!scope.has(other))) continue;
        let shared=0, common=0;
        for(const [k,v] of a) if(b.has(k)) { shared+=Math.min(v,b.get(k)); common++; }
        if(shared) out.push({id:other,score:shared/(sums.get(id)+sums.get(other)-shared),common,shared});
      }
      return out.sort((x,y)=>y.score-x.score || compare(nodes[x.id],nodes[y.id])).slice(0,limit);
    }
    // One shortest directed chain. Never cross a suggested connection here.
    function path(from,to) {
      if(!vectors.has(to)||!vectors.has(from))return [];
      const queue=[to], next=new Map([[to,null]]);
      for(const id of queue) {
        if(id===from) {
          const route=[];
          for(let k=from;k;k=next.get(k))route.push(k);
          return route;
        }
        for(const p of nodes[id].prerequis) if(!next.has(p)){
          next.set(p,id);queue.push(p);
        }
      }
      return [];
    }
    // Restrict the visible network, preserving the complete vectors used to
    // compare two concepts even when their common prerequisites precede them.
    function forGrade(grade) {
      const visible=grade?ordered.filter(n=>n.classe===grade):ordered;
      const ids=new Set(visible.map(n=>n.id));
      const within=e=>ids.has(e.from)&&ids.has(e.to);
      return {ordered:visible,ids,edges:grade?edges.filter(within):edges,
        adjacent:grade?new Map(visible.map(n=>[n.id,adjacent.get(n.id).filter(within)])):adjacent};
    }
    return {edges, ordered, vectors, adjacent, nearest, path, forGrade};
  }

  // Deterministic force layout within each subject. Fit each resulting
  // cluster in its own region so labels do not compete with other subjects.
  const regions = { MATH:[239,292,209,230], READ:[676,153,184,99], CT:[676,425,184,99] };
  function layout(graph) {
    const points=new Map();
    for (const [subject,[cx,cy,rx,ry]] of Object.entries(regions)) {
      const group=graph.ordered.filter(n=>n.matiere===subject).map((n,i)=>{
        const grade=grades.indexOf(n.classe)/5-.5;
        const p={id:n.id,x:Math.sin(i*2.4)*rx*.6+grade*rx*.72,y:Math.cos(i*2.4)*ry*.72,
          dx:0,dy:0,gx:grade*rx*1.4};
        points.set(n.id,p);
        return p;
      });
      if(!group.length) continue;
      const localIds=new Set(group.map(p=>p.id));
      const links=graph.edges.filter(e=>e.kind==="prerequis"&&localIds.has(e.from)&&localIds.has(e.to)).map(e=>[points.get(e.from),points.get(e.to)]);
      for(let tick=0;tick<190;tick++) {
        for(let i=0;i<group.length;i++) {
          const p=group[i];
          p.dx+=(p.gx-p.x)*.022;
          p.dy-=p.y*(rx/ry)**2*.013;
          for(let j=0;j<i;j++) {
            const q=group[j], x=p.x-q.x, y=p.y-q.y, d2=x*x+y*y+.01;
            const t=34/d2+Math.max(0,19/Math.sqrt(d2)-1)*.38;
            p.dx+=x*t; p.dy+=y*t; q.dx-=x*t; q.dy-=y*t;
          }
        }
        for (const [p,q] of links) {
          const x=p.x-q.x, y=p.y-q.y;
          const f=.091*Math.max(0,1-24/Math.max(1,Math.hypot(x,y)));
          p.dx-=x*f; p.dy-=y*f; q.dx+=x*f; q.dy+=y*f;
        }
        for (const p of group) {
          const speed=Math.max(1,Math.hypot(p.dx,p.dy)/(12-tick*.06));
          p.x+=p.dx/speed; p.y+=p.dy/speed;
          p.dx*=.44; p.dy*=.44;
        }
      }
      for (const [axis,center,r] of [["x",cx,rx],["y",cy,ry]]) {
        const vals=group.map(p=>p[axis]), min=Math.min(...vals), max=Math.max(...vals);
        for(const p of group) p[axis]=center+(max===min?0:((p[axis]-min)/(max-min)*2-1)*r);
      }
      // A few high-degree nodes otherwise overlap after fitting the group.
      // Leave a clickable centre even beside the selected node.
      for(let pass=0;pass<30;pass++) {
        let moved=false;
        for(let i=0;i<group.length;i++) for(let j=0;j<i;j++) {
          const p=group[i],q=group[j],dx=p.x-q.x,dy=p.y-q.y;
          if(dx*dx+dy*dy>=361)continue;
          const t=(19/Math.max(.01,Math.hypot(dx,dy))-1)*.51;
          p.x+=dx*t;p.y+=dy*t;q.x-=dx*t;q.y-=dy*t;moved=true;
        }
        if(!moved)break;
      }
    }
    return points;
  }
  if (typeof module!=="undefined" && module.exports) module.exports={buildGraph,layout};
  if (typeof document==="undefined") return;

  const escape = str=>String(str??"").replaceAll("&","&amp;").replaceAll("<","&lt;")
    .replaceAll(">","&gt;").replaceAll('"',"&quot;").replaceAll("'","&#39;");
  const fmt = v=>(v*100).toFixed(1).replace(".",",")+" %";
  const icons={
    space:"M12 2l9 5v10l-9 5-9-5V7zM3 7l9 5 9-5m-9 5v10",
    aim:"M5 12a7 7 0 1 0 14 0 7 7 0 1 0-14 0M2 12h5m10 0h5M12 2v5m0 10v5M12 12h.01",
    plus:"M12 5v14M5 12h14", minus:"M5 12h14",
    fit:"M9 4H4v5m11-5h5v5M4 15v5h5m11-5v5h-5",
    expand:"M4 10V4h6m4 0h6v6M4 14v6h6m4 0h6v-6M4 4l6 6m10-6-6 6M4 20l6-6m10 6-6-6",
    back:"M10 5l-7 7 7 7M3 12h18",
    network:"M7 15l3-8 7 7M7 15l10-1M4 17a3 3 0 1 0 6 0 3 3 0 1 0-6 0M8 5a3 3 0 1 0 6 0 3 3 0 1 0-6 0M15 16a3 3 0 1 0 6 0 3 3 0 1 0-6 0",
    local:"M3 6h5l5 6 5-6h3M3 18h5l5-6 5 6h3",
    similar:"M2 12a10 10 0 1 0 20 0 10 10 0 1 0-20 0M7 12a5 5 0 1 0 10 0 5 5 0 1 0-10 0M12 12h.01"
  };
  const icon=k=>'<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+icons[k]+'"/></svg>';
  const tool=(k,title)=>'<button type="button" data-action="'+k+'" title="'+title+'" aria-label="'+title+'">'+icon(k)+'</button>';
  const plural=(n,a,b=a+"s")=>n+" "+(n===1?a:b);
  const solidLine=(from,to,margin)=>{
    const x=to.x-from.x,y=to.y-from.y, k=Math.max(0,1-margin/(Math.hypot(x,y)||1));
    return "M"+from.x+","+from.y+"L"+(from.x+x*k)+","+(from.y+y*k);
  };
  // Both renderers and the legend share this palette. No edge takes its colour from a point.
  const edgeColor={prerequis:"#ffffff",passerelle:"#60f2ad",reemploi:"#ff3030",similar:"#a5a5aa"};
  const dash={prerequis:"",passerelle:"7 5",reemploi:"2 5",similar:"4 4"};
  let mapId=0;
  function mount(root, {nodes,selected,grade="",select,link,open,focusOnLoad=false}) {
    const graph=buildGraph(nodes), prefix="km"+(++mapId);
    let positions, space;
    const all=graph.ordered.map(n=>n.id);
    if(!all.length)return;
    const available=grades.filter(g=>graph.ordered.some(n=>n.classe===g));
    if(!available.includes(grade))grade="";
    let scope=graph.forGrade(grade),mode="space";
    let active=scope.ids.has(selected)?selected:scope.ordered[0].id;
    let zoom=1, offset=[0,0], scene=new Map(), edges=[], drag, suppressClick=false, route=[];
    const history=[];
    const own=(e,id)=>e.from===id?e.to:e.from;
    root.classList.add("km");
    root.innerHTML=`
      <div class="km-top">
        <div class="km-modes" role="group" aria-label="Vue des connaissances">${Object.entries(modes).map(([id,title])=>
          '<button type="button" data-mode="'+id+'">'+icon(id)+title+'</button>').join("")}</div>
        <select class="km-grade" aria-label="Classe" name="classe">
          <option value="">Toutes les classes</option>
          ${available.map(g=>'<option value="'+g+'">'+(g==="CP2"?"CP / CP2":g)+'</option>').join("")}
        </select>
        <span class="km-stats" aria-live="polite"></span>
        ${tool("expand","Agrandir la carte")}
      </div>
      <div class="km-body">
        <div class="km-visual">
          <div class="km-canvas">
            <canvas class="km-space" tabindex="0" aria-label="Réseau des connaissances en trois dimensions"></canvas>
            <div class="km-space-key" aria-hidden="true">${Object.entries(subjects).map(([key,label])=>
              '<span style="--subject:'+colors[key]+'">'+label+'</span>').join("")}</div>
            <div class="km-space-actions">
              <button type="button" data-action="aim" title="Zoomer sur la notion sélectionnée">${icon("aim")}Centrer</button>
              <button type="button" data-action="isolate" aria-pressed="false">Isoler les liens</button>
            </div>
            <div class="km-gestures">Glisser pour tourner · Choisir un point pour zoomer</div>
            <span class="km-hint" aria-hidden="true"></span>
            <svg class="km-field" viewBox="0 0 900 562" role="group" aria-label="Carte des notions. Utilisez les flèches pour parcourir les points et Entrée pour en sélectionner un.">
              <defs>${Object.keys(edgeColor).map(k=>'<marker id="'+prefix+k+'" markerWidth="7" markerHeight="7" refX="5" refY="3" orient="auto" markerUnits="userSpaceOnUse"><path d="M0 0L6 3L0 6Z" fill="'+edgeColor[k]+'"/></marker>').join("")}</defs>
              <g class="km-layer"></g>
            </svg>
            <div class="km-tip" hidden></div>
          </div>
          <div class="km-controls">
            <div class="km-pan">${tool("plus","Zoom avant")}${tool("minus","Zoom arrière")}${tool("fit","Recentrer")}</div>
            <div class="km-legend" aria-label="Types de liens"></div>
          </div>
        </div>
        <div class="km-info" role="region" aria-label="Notion sélectionnée"></div>
      </div>`;
    const $=selector=>root.querySelector(selector), field=$(".km-field"), layer=$(".km-layer");
    const info=$(".km-info"), tip=$(".km-tip"), legend=$(".km-legend");
    const canvas=$(".km-space"), gradePicker=$(".km-grade");
    gradePicker.value=grade;
    gradePicker.onchange=()=>changeGrade(gradePicker.value);
    if(!window.MekalioSpace || !canvas.getContext("2d")) {
      mode="network";
      $("[data-mode=space]").remove();
    }
    const color=id=>colors[nodes[id].matiere];
    function nearby(id) {
      return scope.adjacent.get(id);
    }
    function drawDetails(recommendations) {
      const n=nodes[active], near=nearby(active);
      const row=(id,tag,extra="")=>`<button type="button" class="km-row" data-id="${escape(id)}" style="--subject:${color(id)}">
        <span class="km-row-code">${escape(id)} <span>${escape(tag)}</span></span>
        <span>${escape(nodes[id].title)}</span>${extra?'<small>'+escape(extra)+'</small>':""}</button>`;
      const related=(title,list)=>list.length?'<h4>'+title+' · '+list.length+'</h4>'+list.join(""):"";
      const direct=incoming=>near.filter(e=>(e.to===active)===incoming && e.kind==="prerequis")
        .map(e=>row(own(e,active),incoming?"→ "+active:active+" →"));
      const optional=near.filter(e=>e.kind!=="prerequis").map(e=>row(own(e,active),
        (e.kind==="passerelle"?"Passerelle":"Réemploi")+(e.to===active?" · reçu":" · transmis"),e.usage));
      const vector=graph.vectors.get(active);
      const similar=recommendations.map(r=>row(r.id,fmt(r.score))+
        '<details class="km-common" data-peer="'+escape(r.id)+'"><summary>'+
        plural(r.common,"acquis commun","acquis communs")+'</summary><div></div></details>');
      const earlier=mode==="local"?all.filter(id=>scope.ids.has(id)&&vector.has(id)):[];
      const start=earlier.length?
        '<label class="km-path">Remonter à un acquis<select data-start><option value="">Tous les liens directs</option>'+
        earlier.map(id=>'<option value="'+escape(id)+'" '+(route[0]===id?"selected":"")+'>'+
        escape(id+" · "+nodes[id].title)+'</option>').join("")+'</select></label>':"";
      const list=route.length?related("Étapes vers "+escape(active),route.map((id,i)=>row(id,(i+1)+" / "+route.length))):
        (related("Prérequis",direct(true))+related("Suites directes",direct(false))+related("Liens facultatifs",optional)||
           '<p>Aucun lien visible pour cette notion.</p>');
      info.innerHTML=`<div class="km-info-head" style="--subject:${color(active)}">
          <div class="km-id">${history.length?tool("back","Revenir à la notion précédente"):""}<i></i>${escape(active)} · ${subjects[n.matiere]}</div>
          <h3 aria-live="polite">${escape(n.title)}</h3>
          <p>${escape(n.invariant)}</p>
          <a class="km-open" href="${escape(link(active,grade))}">Voir la fiche complète <span aria-hidden="true">↗</span></a>
        </div>`+(mode==="similar"?
          `<details class="km-why"><summary>Comment lire les scores ?</summary>
          Chaque notion a un vecteur de ${all.length} valeurs. Un prérequis direct vaut 2, un acquis indirect vaut 1 et les autres valent 0. On divise la somme des minima par celle des maxima (indice de Jaccard pondéré).
          <br>${escape(active)} mobilise ${vector.size} acquis. Une proximité ne crée aucune obligation.</details>`+
          (related("Acquis proches",similar)||'<p>Pas de prérequis commun à comparer.</p>'):
          start+list);
      if(grade&&mode!=="similar"&&near.length<graph.adjacent.get(active).length){
        const count=graph.adjacent.get(active).length-near.length;
        info.insertAdjacentHTML("beforeend",'<p class="km-other">'+plural(count,"lien avec d’autres classes","liens avec d’autres classes")+' · <button type="button" data-action="all-grades">Toutes les classes</button></p>');
      }
      for(const details of info.querySelectorAll("[data-peer]")){
        details.ontoggle=()=>{
          if(!details.open)return;
          const peer=graph.vectors.get(details.dataset.peer);
          details.querySelector("div").innerHTML=all.filter(id=>vector.has(id)&&peer.has(id))
            .map(id=>row(id,vector.get(id)===2&&peer.get(id)===2?"Direct des deux côtés":"")).join("");
        };
      }
      const selector=info.querySelector("[data-start]");
      if(selector)selector.onchange=()=>{
        route=graph.path(selector.value,active);
        fit();redraw();
        info.querySelector("[data-start]").focus({preventScroll:true});
      };
      info.scrollTop=0;
    }

    function outline(x,y,label,anchor="start",fill="#9cacbe",size=15) {
      return `<text x="${x}" y="${y}" fill="${fill}" font-size="${size}" font-weight="750" text-anchor="${anchor}" class="km-outline">${escape(label)}</text>`;
    }
    function redraw() {
      tip.hidden=true;
      root.dataset.view=route.length?"route":mode;
      for(const button of root.querySelectorAll("[data-mode]"))
        button.setAttribute("aria-pressed",button.dataset.mode===mode);
      if(mode==="space"){
        if(!space){
          space=window.MekalioSpace.create({root,canvas,nodes,colors,subjects,edgeColor,dash,choose:pick});
          root._releaseMap=space.hide;
        }
        space.sync(active,scope,focusOnLoad);
        focusOnLoad=false;
        drawLegend(false);
        drawDetails([]);
        return;
      }
      space?.hide();
      positions ||= layout(scope);
      const network=mode==="network", similar=mode==="similar";
      const recommendations=similar?graph.nearest(active,8,scope.ids):[];
      let headers="", parts="";
      scene=new Map();
      if(network) {
        scene=positions;
        for(const [s,[cx,cy,rx,ry]] of Object.entries(regions)) {
          const n=scope.ordered.filter(x=>x.matiere===s).length;
          if(n)headers+=outline(cx-rx,cy-ry-25,subjects[s]+"   ·   "+n,"start",colors[s],18);
        }
        edges=scope.edges;
      } else if(route.length){
        edges=[];
        const separation=Math.min(112,484/(route.length-1));
        route.forEach((id,i)=>{
          scene.set(id,{x:175,y:281+separation*(i-(route.length-1)/2)});
          if(i)edges.push({from:route[i-1],to:id,kind:"prerequis"});
        });
      } else if (similar) {
        scene.set(active,{x:450,y:278});
        // Distance indicates increasing dissimilarity. Angles separate labels.
        recommendations.forEach((r,i)=>{
          const a=i*Math.PI*2/recommendations.length-Math.PI/2;
          const radius=155+62*(1-r.score);
          scene.set(r.id,{x:450+Math.cos(a)*radius,y:278+Math.sin(a)*radius,score:r.score});
        });
        edges=recommendations.map(r=>({kind:"similar",from:active,to:r.id}));
        if(!edges.length)headers+=outline(450,355,"Aucun acquis en commun","middle","#b5c8df",18);
      } else {
        scene.set(active,{x:450,y:288});
        edges=nearby(active);
        for(const left of [true,false]){
          const ids=edges.filter(e=>(e.to===active)===left).map(e=>own(e,active));
          const x=left?230:670;
          headers+=outline(left?32:868,32,left?"En amont":"En aval",left?"start":"end","#b1c2db",18);
          if(!ids.length)headers+=outline(x,294,"Aucun lien","middle");
          ids.forEach((id,i)=>scene.set(id,{x,y:52+468*(i+.5)/ids.length,left}));
        }
      }
      const highlighted=e=>route.length||e.from===active||e.to===active;
      const close=new Set(nearby(active).map(e=>own(e,active)));
      const radius=id=>route.length?(route.length>12?5:9):!network?(id===active?16:10):
        id===active?9.5:Math.min(7.5,3.8+nearby(id).length*.34);
      for(const e of [...edges].sort((a,b)=>Number(highlighted(a))-Number(highlighted(b)))) {
        const hot=highlighted(e), from=scene.get(e.from), to=scene.get(e.to);
        const stroke=edgeColor[e.kind];
        const path=solidLine(from,to,radius(e.to)+(e.to===active?6:4));
        const opacity=hot ? .96 : e.kind==="prerequis" ? .17 : .31;
        const arrow=hot&&!similar?'marker-end="url(#'+prefix+e.kind+')"':"";
        parts+=`<path d="${path}" stroke="${stroke}" stroke-opacity="${opacity}" stroke-width="${hot?2.2:1.15}" stroke-dasharray="${dash[e.kind]||"none"}" ${arrow}/>`;
      }
      parts+=headers;
      const byFocus=([id])=>id===active?2:close.has(id)?1:0;
      for(const [id,p] of [...scene].sort((a,b)=>byFocus(a)-byFocus(b))){
        const selected=id===active, hot=close.has(id)||selected||!network;
        const c=color(id), r=radius(id);
        const opacity=hot?1:.86;
        const accessible=id+" · "+nodes[id].title+(p.score?" · "+fmt(p.score):"");
        parts+=`<g data-point="${escape(id)}" transform="translate(${p.x} ${p.y})" opacity="${opacity}" role="button" aria-label="${escape(accessible)}" aria-pressed="${selected}" tabindex="${selected?0:-1}">`;
        parts+=`<circle r="${network?9.4:Math.max(13,r+5)}" fill="transparent"/>`;
        if(selected||hot&&network)
          parts+=`<circle r="${r+(selected?7:3.3)}" fill="${c}" fill-opacity=".17" stroke="${selected?"white":c}" stroke-width="${selected?2:1.2}"/>`;
        parts+=`<circle class="km-dot" r="${r}" fill="${c}" stroke="${hot?"#ffffff":"#141416"}" stroke-width="${hot?1.6:.9}"/>`;
        if(route.length){
          const title=nodes[id].title;
          parts+=outline(-25,6,id,"end",c,19)+outline(26,6,title.length>63?title.slice(0,61)+"…":title,"start","#e4edf9",18);
        } else if(!network&&!selected) {
          if(similar){
            const x=p.x<430?-18:p.x>470?18:0, y=x?-2:p.y<275?-41:31;
            const align=x<0?"end":x>0?"start":"middle";
            parts+=outline(x,y,id,align,c,19)+outline(x,y+20,fmt(p.score),align,"white",16);
          } else {
            const align=p.left?"end":"start", dx=p.left?-21:21, title=nodes[id].title;
            parts+=outline(dx,-2,id,align,c,17)+outline(dx,17,title.length>25?title.slice(0,23).trimEnd()+"…":title,align,"#d4dfeb",14);
          }
        } else if(selected) {
          const codeY=network&&p.y<80?37:-26;
          const offsetX=network?Math.max(64,Math.min(836,p.x))-p.x:0;
          parts+=outline(offsetX,codeY,id,"middle","white",network?17:21);
          if(!network) {
            const lines=[""];
            for(const w of nodes[id].title.split(" ")) {
              if((lines.at(-1)+" "+w).length>25)lines.push("");
              lines[lines.length-1]=(lines.at(-1)+" "+w).trim();
            }
            lines.forEach((t,j)=>{parts+=outline(0,47+21*j,t,"middle",c,17);});
          }
        }
        parts+="</g>";
      }
      layer.innerHTML=parts;
      $(".km-stats").textContent=plural(scene.size,"notion")+" · "+plural(edges.length,similar?"proximité":"lien");
      drawLegend(similar);
      drawDetails(recommendations);
    }
    function drawLegend(similar){
      legend.innerHTML=route.length?'<button type="button" data-mode="local">← Liens directs</button> Un chemin de prérequis parmi les plus courts.':
        similar?"Plus le score est élevé, plus les deux notions partagent les mêmes acquis.":
        Object.entries(kinds).map(([k,title])=>`<span>
        <svg viewBox="0 0 26 10" width="26" height="10" aria-hidden="true"><path stroke="${edgeColor[k]}" stroke-width="2" stroke-dasharray="${dash[k]||"none"}" d="M0 5H23"/><path fill="${edgeColor[k]}" d="M20 1L26 5L20 9Z"/></svg>${title}</span>`).join("");
    }
    function transform() {
      layer.setAttribute("transform",`translate(${offset[0]} ${offset[1]}) scale(${zoom})`);
      $("[data-action=plus]").disabled=zoom>=5;
      $("[data-action=minus]").disabled=zoom<=.6;
      tip.hidden=true;
    }
    function fit() {zoom=1;offset=[0,0];transform();}
    function scale(factor,x=450,y=281) {
      const next=Math.min(5,Math.max(.6,zoom*factor));
      offset=[x,y].map((v,i)=>v+(offset[i]-v)*next/zoom);
      zoom=next;
      transform();
    }
    function changeGrade(next,id,emit=true){
      grade=next;
      gradePicker.value=next;
      scope=graph.forGrade(next);
      positions=null;
      route=[];
      history.length=0;
      active=id||(scope.ids.has(active)?active:(scope.ordered.find(n=>n.matiere==="MATH")||scope.ordered[0]).id);
      fit();redraw();
      if(emit)select?.(active,grade);
    }
    function pick(id,emit=true,save=true) {
      if (!nodes[id]||id===active) return;
      if(!scope.ids.has(id))return changeGrade("",id,emit);
      if(save)history.push(active);
      route=[];
      active=id;
      if(mode==="network"&&zoom>1) {
        const pos=positions.get(id);
        if(pos.x*zoom+offset[0]<20||pos.x*zoom+offset[0]>880||pos.y*zoom+offset[1]<20||pos.y*zoom+offset[1]>540) {
          offset=[450-pos.x*zoom,281-pos.y*zoom];transform();
        }
      } else if(mode!=="space")fit();
      redraw();
      if(emit)select?.(id,grade);
    }
    function pointOf(target) {return target.closest("[data-point]");}
    function tooltip(group) {
      if (!group){tip.hidden=true;return;}
      const id=group.dataset.point, p=group.querySelector(".km-dot").getBoundingClientRect();
      const box=field.parentElement.getBoundingClientRect();
      const edge=nearby(active).find(e=>own(e,active)===id);
      const extra=edge&&mode!=="similar"?" · "+(edge.kind==="prerequis"?(edge.to===active?"Prérequis":"Suite directe"):kinds[edge.kind]):"";
      tip.innerHTML='<strong style="color:'+color(id)+'">'+escape(id+" · "+subjects[nodes[id].matiere])+"</strong>"+
        escape(nodes[id].title)+escape(extra);
      tip.hidden=false;
      tip.style.left=Math.max(4,Math.min(box.width-tip.offsetWidth-4,p.left-box.left+(p.width-tip.offsetWidth)/2))+"px";
      const y=p.top-box.top-tip.offsetHeight-12;
      tip.style.top=(y>0?y:p.bottom-box.top+10)+"px";
    }
    function action(k) {
      if(k==="all-grades")return changeGrade("");
      if(mode==="space" && ["plus","minus","fit","aim","isolate"].includes(k))return space.act(k);
      if(k==="plus"||k==="minus")scale(k==="plus"?1.28:1/1.28);
      if(k==="fit")fit();
      if(k==="back")pick(history.pop(),true,false);
      if(k==="expand"){
        const expanded=root.classList.toggle("km-expanded");
        const b=$("[data-action=expand]");
        b.setAttribute("aria-label",b.title=expanded?"Réduire la carte":"Agrandir la carte");
        b.setAttribute("aria-pressed",expanded);
        b.focus({preventScroll:true});
      }
    }
    root.onclick=e=>{
      if(e.target.closest(".km-open")&&!e.metaKey&&!e.ctrlKey&&!e.shiftKey&&!e.altKey){
        if(root.classList.contains("km-expanded"))action("expand");
        if(open?.(active))e.preventDefault();
        return;
      }
      const btn=e.target.closest("button"), group=pointOf(e.target);
      if(group){if(!suppressClick)pick(group.dataset.point);return;}
      if(!btn)return;
      const d=btn.dataset;
      if(d.id)pick(d.id);
      if(d.mode){mode=d.mode;route=[];if(mode!=="space")fit();redraw();}
      if(d.action)action(d.action);
    };
    root.onkeydown=e=>{
      if(e.key==="Escape"){
        if(root.classList.contains("km-expanded"))action("expand");else action("fit");
      }
      const item=pointOf(e.target);
      if(!item)return;
      const id=item.dataset.point;
      if(e.key==="Enter"||e.key===" "){
        e.preventDefault();pick(id);
        $('[aria-pressed=true][data-point]').focus({preventScroll:true});
      }
      const diff={ArrowUp:-1,ArrowLeft:-1,ArrowRight:1,ArrowDown:1}[e.key];
      if(diff){
        e.preventDefault();
        const ids=[...scene.keys()];
        const next=ids[(ids.indexOf(id)+ids.length+diff)%ids.length];
        const p=scene.get(next);
        if(zoom>1){offset=[450-zoom*p.x,281-zoom*p.y];transform();}
        $('[data-point="'+next+'"]').focus({preventScroll:true});
      }
    };
    field.onfocusin=e=>tooltip(pointOf(e.target));
    field.onfocusout=field.onpointerleave=()=>{tip.hidden=true;};
    field.onwheel=e=>{
      if(e.ctrlKey||e.metaKey||e.deltaY===0)return;
      const rect=field.getBoundingClientRect(), unit=Math.min(rect.width/900,rect.height/562);
      if(e.deltaY>0&&zoom<=1&&!root.classList.contains("km-expanded"))return;
      e.preventDefault();
      scale(e.deltaY<0?1.12:1/1.12,450+(e.clientX-rect.left-rect.width/2)/unit,281+(e.clientY-rect.top-rect.height/2)/unit);
    };
    field.onpointerdown=e=>{
      if(e.button!==0||!e.isPrimary)return;
      drag={x:e.clientX,y:e.clientY,id:e.pointerId,start:offset};
      suppressClick=false;
    };
    field.onpointermove=e=>{
      if(!drag||drag.id!==e.pointerId){
        if(e.pointerType!=="touch")tooltip(pointOf(e.target));
        return;
      }
      const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
      if(!suppressClick&&Math.hypot(dx,dy)<5)return;
      suppressClick=true; field.setPointerCapture(e.pointerId);
      const unit=Math.min(field.clientWidth/900,field.clientHeight/562);
      offset=[drag.start[0]+dx/unit,drag.start[1]+dy/unit];transform();
    };
    field.onpointerup=field.onpointercancel=()=>{drag=null;};
    redraw();if(mode!=="space")fit();
    return {choose:id=>pick(id,false)};
  }
  // V2 has only attested, directed relationships. It never infers a link from
  // shared vocabulary, similar vectors or an intention without a target.
  function mountV2(root, data) {
    const { nodes, relations, bridges, grades, subjects } = data;
    const get = selector => root.querySelector(selector);
    const all = selector => [...root.querySelectorAll(selector)];
    const svg = get(".graph-svg"), world = get("[data-map-world]");
    const panel = get("#knowledge-details"), detail = get("[data-map-detail]");
    const stage = get(".graph-stage"), body = get(".graph-body"), enlarge = get('[data-map-action="expand"]');
    const search = get('[name="q"]'), matches = get("#graph-matches");
    const grade = get('[name="grade"]'), coverage = get('[name="coverage"]');
    const tooltip = get(".graph-tooltip"), form = get(".graph-controls");
    const subjectsInputs = all('[name="subject"]'), relationInputs = all('[name="relation"]');
    const checked = inputs => inputs.filter(el => el.checked).map(el => el.value);
    const fold = text => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLocaleLowerCase("fr");
    const searchKeys = new Map(Object.values(nodes).map(n => [n.code, fold(n.code + " " + n.title)]));
    const shortSubjects = { MATH: "Maths", READ: "Lecture", CT: "Pensée crit." };
    const listener = new AbortController();
    const on = (el, type, fn, options = {}) => el.addEventListener(type, fn, {...options, signal: listener.signal});
    const params = new URL(location.href).searchParams;
    const defaultHint = get(".graph-hint").textContent;
    let selected = params.get("unite") || data.selected;
    let positions = new Map(), visible = [], width, height, frame;
    let zoom = 1, offsetX = 0, offsetY = 0, drag = null, moved = false;
    const space = window.MekalioSpace;
    const viewKey = "meka.admin.graph.view";
    const viewButtons = all(".graph-view-switch button");
    const tools = all(".space-controls [aria-pressed]");
    const orientation = get(".space-orientation");
    let mode = params.get("vue");
    if (["2d", "3d"].includes(mode)) {
      try { localStorage.setItem(viewKey, mode); } catch { /* Optional preference. */ }
    } else {
      try { mode = localStorage.getItem(viewKey); } catch { /* Optional preference. */ }
    }
    const turns = {left: [-1,0], right: [1,0], up: [0,-1], down: [0,1]};
    let is3D = mode === "3d", panTool = false;
    let volume, scene, yaw = 0, pitch = 0, rotationFrame = 0;
    let spaceLines = [], spacePoints = [];

    function syncView() {
      root.dataset.view = is3D ? "3d" : "2d";
      svg.setAttribute("aria-label", is3D ? "Graphe 3D par matière et par classe" : "Unités par classe et par matière");
      for (const button of viewButtons) button.setAttribute("aria-pressed", button.dataset.mapAction === root.dataset.view);
      for (const button of tools) button.setAttribute("aria-pressed", button.dataset.mapAction === (panTool ? "pan" : "rotate"));
      if (!selected) get(".graph-hint").textContent = !is3D ? defaultHint :
        (panTool ? "Glissez pour déplacer la carte." : "Glissez pour pivoter. Sélectionnez une unité pour explorer ses liens.");
    }

    function saveFocus() {
      const url = new URL(location.href);
      if (selected) url.searchParams.set("unite", selected);
      else url.searchParams.delete("unite");
      if (grade.value) url.searchParams.set("classe", grade.value);
      else url.searchParams.delete("classe");
      const active = checked(subjectsInputs);
      if (active.length === 1) url.searchParams.set("subject", active[0]);
      else url.searchParams.delete("subject");
      if (is3D) url.searchParams.set("vue", "3d");
      else url.searchParams.delete("vue");
      if (url.href !== location.href) history.replaceState(history.state, "", url);
    }

    function showDetail() {
      const n = nodes[selected];
      panel.hidden = !n;
      body.classList.toggle("has-selection", !!n);
      if (n) get(".graph-hint").textContent = n.code + " · " + n.title;
      else syncView();
      if (!n) { detail.replaceChildren(); return; }
      const section = (title, items, tone) => {
        const entries = items.map(({code, reason, usage}) => `
          <li><button type="button" data-pick="${escape(code)}"><b>${escape(code)}</b>${escape(nodes[code].title)}</button>
          ${reason ? `<p>${escape(reason)}</p>` : ""}${usage ? `<p>${escape(usage)}</p>` : ""}</li>`).join("");
        return `<section class="links-${tone}"><h3>${title} <small>${items.length}</small></h3>
          ${entries ? `<ul>${entries}</ul>` : '<p>Aucune unité reliée.</p>'}</section>`;
      };
      const direct = relations.filter(r => r.type === "prerequisite");
      const before = direct.filter(r => r.source === n.code).map(r => ({code:r.target, reason:r.reason}));
      const after = direct.filter(r => r.target === n.code).map(r => ({code:r.source, reason:r.reason}));
      const cross = bridges.filter(b => b.source === n.code || b.target === n.code)
        .map(b => ({code:b.source === n.code ? b.target : b.source, reason:b.intent, usage:b.usage}));
      const other = relations.filter(r => r.source === n.code && r.type !== "prerequisite")
        .map(r => ({code:r.target, reason:r.type === "recommended" ? "Conseillé" : "Lié"}));
      const intentions = n.intentions.map(item =>
        `<li><b>${escape(subjects[item.subject])}</b><p>${escape(item.intent)}</p></li>`).join("");
      detail.innerHTML = `<div class="subject-${escape(n.subject)}">
        <span class="unit-code">${escape(n.code)}</span>
        <h2>${escape(n.title)}</h2><p>${escape(n.grade)} · ${escape(subjects[n.subject])}</p>
        <div class="record-tags"><span class="badge badge-muted">${n.optional ? "Enrichissement facultatif" : "Socle"}</span>
          <span class="badge ${n.lessons ? "badge-green" : "badge-muted"}">${n.lessons ? "Cours · " + escape(n.course_status || "À vérifier") : "Arbre seul"}</span></div>
        <p class="graph-objective">${escape(n.objective)}</p>
        <p class="graph-numbers">${n.lessons} cours · ${n.exercises} exercices · ${n.errors} erreurs</p>
        <a class="btn btn-primary" href="${escape(n.url)}">Ouvrir la fiche unité →</a></div>
        ${section("Prérequis", before, "before")}${section("Suites directes", after, "after")}
        ${section("Passerelles non bloquantes", cross, "bridge")}
        ${intentions ? `<section><h3>Intentions sans unité cible</h3><ul>${intentions}</ul></section>` : ""}
        ${other.length ? section("Autres relations", other, "other") : ""}`;
      panel.scrollTop = 0;
    }

    function transform() {
      world.setAttribute("transform", `translate(${offsetX} ${offsetY}) scale(${zoom})`);
      get("[data-zoom]").textContent = Math.round(zoom * 100) + " %";
      svg.classList.toggle("zoomed", zoom >= 2.7);
      get('[data-map-action="out"]').disabled = zoom <= 0.65;
      get('[data-map-action="in"]').disabled = zoom >= 8;
      tooltip.hidden = true;
    }

    function fit() {
      zoom = 1;
      offsetX = offsetY = 0;
      transform();
    }

    function center(code = selected) {
      const p = positions.get(code) || {x:width / 2, y:height / 2};
      offsetX = width / 2 - p.x * zoom;
      offsetY = height / 2 - p.y * zoom;
      transform();
    }

    function scale(factor, x = width / 2, y = height / 2) {
      const next = Math.max(0.65, Math.min(8, zoom * factor));
      offsetX = x - (x - offsetX) * next / zoom;
      offsetY = y - (y - offsetY) * next / zoom;
      zoom = next;
      transform();
    }

    function route(edge) {
      // A depends on B in SQL. The arrow points from B to A on the map.
      const reverse = edge.type === "prerequisite";
      const from = positions.get(reverse ? edge.target : edge.source);
      const to = positions.get(reverse ? edge.source : edge.target);
      const dx = to.x - from.x, dy = to.y - from.y, length = Math.hypot(dx, dy) || 1;
      const hot = selected && (edge.source === selected || edge.target === selected);
      const margin = to.radius + (hot ? 3.7 : 1);
      if (is3D) {
        const inset = Math.min(.5, margin / length);
        return `M${from.x} ${from.y} L${to.x - dx * inset} ${to.y - dy * inset}`;
      }
      const bend = Math.min(edge.type === "bridge" ? 52 : 25, length * 0.12);
      const cx = (from.x + to.x) / 2 - dy * bend / length;
      const cy = (from.y + to.y) / 2 + dx * bend / length;
      const inset = margin / (Math.hypot(to.x - cx, to.y - cy) || 1);
      const endX = to.x - (to.x - cx) * inset, endY = to.y - (to.y - cy) * inset;
      return `M${from.x} ${from.y} Q${cx} ${cy} ${endX} ${endY}`;
    }

    function project() {
      positions = space.projectVolume(scene, yaw, pitch);
      const degrees = radians => Math.round(radians * 180 / Math.PI) + "°";
      orientation.textContent = "Rotation " + degrees(yaw) + " · Inclinaison " + degrees(pitch);
    }

    function pointTransform(p) {
      return `translate(${p.x} ${p.y})` + (is3D ? ` scale(${p.radius / 5})` : "");
    }

    function orderByDepth() {
      // Preserve hit testing for the frontmost points once the camera stops.
      const focus = document.activeElement;
      const depth = ([point, code]) => positions.get(code).depth +
        (selected === code ? 2000 : point.classList.contains("neighbor") ? 1000 : 0);
      spacePoints.sort((a, b) => depth(a) - depth(b));
      world.append(...spacePoints.map(([point]) => point));
      if (world.contains(focus)) focus.focus({preventScroll: true});
    }

    // Rotate only the camera. Never rebuild the graph or the side panel during a drag.
    function rotate(horizontal, vertical) {
      if (!is3D || !scene) return;
      yaw = Math.atan2(Math.sin(horizontal), Math.cos(horizontal));
      pitch = Math.max(-Math.PI / 2, Math.min(Math.PI / 2, vertical));
      if (rotationFrame) return;
      rotationFrame = requestAnimationFrame(() => {
        rotationFrame = 0;
        if (!is3D) return;
        project();
        for (const [path, edge] of spaceLines) path.setAttribute("d", route(edge));
        for (const [point, code] of spacePoints) {
          const p = positions.get(code);
          point.setAttribute("transform", pointTransform(p));
          point.setAttribute("opacity", p.opacity);
        }
        if (!drag) orderByDepth();
        tooltip.hidden = true;
      });
    }

    function turn([x, y]) {
      rotate(yaw + x * Math.PI / 12, pitch - y * Math.PI / 12);
    }

    function redraw() {
      cancelAnimationFrame(rotationFrame);
      rotationFrame = 0;
      spaceLines = [];
      spacePoints = [];
      width = svg.clientWidth;
      height = svg.clientHeight;
      if (!width || !height) return;
      svg.setAttribute("viewBox", `0 0 ${width} ${height}`);
      const active = checked(subjectsInputs), kinds = checked(relationInputs);
      const term = fold(search.value.trim());
      visible = Object.values(nodes).filter(n => active.includes(n.subject) && (!grade.value || n.grade === grade.value)
        && (!coverage.value || n.lessons > 0) && searchKeys.get(n.code).includes(term));
      let layout = {bands: [], labels: []};
      if (is3D) {
        volume ||= space.layoutVolume(Object.values(nodes), relations, grades);
        scene = space.frameVolume(volume, visible, width, height);
        project();
      } else {
        layout = space.layoutBands(visible, grades.filter(g => visible.some(n => n.grade === g)),
          active.filter(s => visible.some(n => n.subject === s)), width, height);
        positions = layout.positions;
      }
      const paths = [], highlights = [], neighbors = new Map();
      const edges = [...relations, ...bridges].filter(edge =>
        kinds.includes(edge.type) && positions.has(edge.source) && positions.has(edge.target));
      const crosses = edges.filter(e => e.type === "bridge").length;
      get('[data-count="nodes"]').textContent = visible.length;
      get('[data-count="relations"]').textContent = edges.length - crosses;
      get('[data-count="bridges"]').textContent = crosses;
      get(".graph-empty").hidden = visible.length > 0;
      svg.classList.toggle("has-focus", !!selected);
      for (const edge of edges) {
        const touch = selected && (edge.source === selected || edge.target === selected);
        let role = "";
        if (touch) {
          const outgoing = edge.source === selected;
          const neighbor = outgoing ? edge.target : edge.source;
          role = edge.type === "bridge" ? "bridge" : edge.type === "prerequisite" ? (outgoing ? "before" : "after") : "other";
          if (!neighbors.has(neighbor) || role !== "other") neighbors.set(neighbor, role);
        }
        const marker = edge.type === "prerequisite" ? ' marker-end="url(#prerequisite-arrow)"' : "";
        const html = `<path class="graph-edge edge-${edge.type} ${role ? "active " + role : ""}" data-edge="${edge.type}" d="${route(edge)}"${marker}/>`;
        (touch ? highlights : paths).push({edge, html});
      }
      const bands = layout.bands.map(({x,y,width:w,height:h,grade}) =>
        `<rect class="grade-band" data-grade="${escape(grade)}" x="${x+1.5}" y="${y+1.5}" width="${w-3}" height="${h-3}" rx="8"/>`);
      const labels = layout.labels.map(({x,y,name}) =>
        `<text class="band-label subject-${escape(name)}" x="${x}" y="${y}">${escape(shortSubjects[name] || name)}</text>`);
      const priority = n => (n.code === selected ? 2000 : neighbors.has(n.code) ? 1000 : 0) + positions.get(n.code).depth;
      const ordered = is3D ? [...visible].sort((a,b) => priority(a) - priority(b)) : visible;
      const points = ordered.map(n => {
        const p = positions.get(n.code);
        const {spacing = 16, fullCode = true, fontSize = 5, labelY = 10} = p;
        const r = is3D ? 5 : p.radius;
        const focused = selected === n.code, role = neighbors.get(n.code);
        const label = n.code + " · " + n.title + (n.optional ? " · Enrichissement facultatif" : "") + (n.lessons ? " · Contenu importé" : " · Arbre seul");
        const cls = ["graph-point", "subject-" + n.subject, n.lessons ? "imported" : "tree-only",
          n.optional ? "optional" : "", focused ? "selected" : role ? "neighbor " + role : ""].join(" ");
        const ring = focused || role ? `<circle class="node-ring" r="${r+2.7}"/>` : "";
        const badge = n.optional ? `<path class="optional-badge" d="M0 ${-r-2} L${r+2} 0 0 ${r+2} ${-r-2} 0 Z"/>` : "";
        const name = fullCode ? n.code : n.code.split("-").pop();
        return `<g data-point="${escape(n.code)}" role="button" tabindex="${focused || (!selected && n === visible[0]) ? 0 : -1}"
          aria-pressed="${focused}" aria-label="${escape(label)}" class="${cls}" transform="${pointTransform(p)}" opacity="${p.opacity ?? 1}">
          <circle r="${Math.max(5,spacing * .46)}" class="hit"/>${ring}${badge}<circle r="${r}" class="node-dot"/>
          <text class="node-label ${spacing >= 32 ? "permanent" : ""}" y="${labelY}"
            font-size="${fontSize}">${escape(name)}</text></g>`;
      });
      const lines = paths.concat(highlights);
      world.innerHTML = bands.concat(lines.map(line => line.html), labels, points).join("");
      if (is3D) {
        spaceLines = all("[data-edge]").map((path,i) => [path, lines[i].edge]);
        spacePoints = all("[data-point]").map(point => [point, point.dataset.point]);
      }
      transform();
    }

    function showMatches() {
      const term = search.value.trim();
      matches.hidden = !term || document.activeElement !== search;
      if (matches.hidden) return;
      matches.innerHTML = visible.slice(0, 12).map(n => `<button type="button" data-pick="${escape(n.code)}">
        <b>${escape(n.code)}</b> ${escape(n.title)}</button>`).join("") || "<span>Aucun résultat</span>";
    }

    function choose(code, focus = false) {
      if (!Object.hasOwn(nodes, code)) return;
      if (grade.value && grade.value !== nodes[code].grade) grade.value = "";
      subjectsInputs.find(input => input.value === nodes[code].subject).checked = true;
      if (!nodes[code].lessons) coverage.value = "";
      search.value = "";
      matches.hidden = true;
      selected = code;
      showDetail();
      redraw();
      if (zoom > 1) center();
      else fit();
      saveFocus();
      if (focus) get('.selected[data-point]')?.focus({preventScroll:true});
      if (panel.getBoundingClientRect().top >= svg.getBoundingClientRect().bottom - 1) {
        panel.scrollIntoView({block:"nearest", behavior:"instant"});
      }
    }

    function filter() {
      selected = null;
      yaw = pitch = 0;
      showDetail();
      fit();
      redraw();
      showMatches();
      saveFocus();
    }

    function expand(open) {
      const label = open ? "Réduire la carte" : "Agrandir la carte";
      enlarge.setAttribute("aria-label", label);
      enlarge.title = label;
      if (open) {
        stage.append(body);
        stage.showModal();
      } else {
        stage.close();
        stage.before(body);
      }
      enlarge.focus({preventScroll: true});
    }

    function action(name) {
      if (name === "expand") return expand(!stage.open);
      if (name === "3d" || name === "2d") {
        if (root.dataset.view === name) return;
        is3D = name === "3d";
        panTool = false;
        yaw = pitch = 0;
        syncView();
        fit();
        redraw();
        saveFocus();
        try { localStorage.setItem(viewKey, name); } catch { /* Optional preference. */ }
        return;
      }
      if (name === "pan" || name === "rotate") {
        panTool = name === "pan";
        syncView();
        return;
      }
      if (is3D && Object.hasOwn(turns, name)) turn(turns[name]);
      if (name === "in") scale(1.35);
      if (name === "out") scale(1/1.35);
      if (name === "center") center();
      if (name === "fit") {
        if (is3D) { yaw = pitch = 0; redraw(); }
        fit();
      }
      if (name === "close") {
        const previous = selected;
        filter();
        [...world.querySelectorAll("[data-point]")].find(p => p.dataset.point === previous)?.focus({preventScroll:true});
      }
      if (name === "reset") {
        panTool = false;
        form.reset();
        search.value = grade.value = coverage.value = "";
        for (const el of [...subjectsInputs, ...relationInputs]) el.checked = true;
        filter();
      }
    }

    function tip(target) {
      const n = nodes[target?.dataset.point];
      if (!n) { tooltip.hidden = true; return; }
      tooltip.textContent = n.code + " · " + n.title;
      tooltip.hidden = false;
      const box = svg.getBoundingClientRect(), node = target.getBoundingClientRect();
      const left = node.left + node.width / 2 - box.left - tooltip.offsetWidth / 2;
      tooltip.style.left = Math.max(4, Math.min(width - tooltip.offsetWidth - 4, left)) + "px";
      const top = node.top - box.top - tooltip.offsetHeight - 5;
      tooltip.style.top = (top < 2 ? node.bottom - box.top + 4 : top) + "px";
    }

    on(root, "click", event => {
      const button = event.target.closest("[data-map-action], [data-pick]");
      if (button?.dataset.mapAction) action(button.dataset.mapAction);
      else if (button?.dataset.pick) choose(button.dataset.pick, event.detail === 0);
      else if (!event.target.closest(".graph-search")) matches.hidden = true;
    });
    on(root, "change", event => {
      if (event.target.matches('[name="relation"]')) redraw();
      else if (event.target !== search) filter();
    });
    on(search, "input", filter);
    on(search, "focus", showMatches);
    on(root, "focusout", event => {
      if (!event.relatedTarget?.closest(".graph-search") && event.relatedTarget) matches.hidden = true;
    });
    on(form, "submit", event => {
      event.preventDefault();
      if (visible.length) choose(visible[0].code, true);
    });
    on(root, "keydown", event => {
      if (event.key === "Escape") {
        if (stage.open) return;
        if (!matches.hidden) matches.hidden = true;
        else if (selected) action("close");
        return;
      }
      if (event.key === "ArrowDown" && event.target === search && !matches.hidden) {
        event.preventDefault();
        matches.querySelector("button")?.focus();
      }
    });
    on(stage, "cancel", event => { event.preventDefault(); expand(false); });
    const pointers = new Map();
    let pinch;
    function touchPair() {
      const [a, b] = pointers.values();
      const box = svg.getBoundingClientRect();
      return {x: (a.x + b.x) / 2 - box.left, y: (a.y + b.y) / 2 - box.top,
        distance: Math.hypot(a.x - b.x, a.y - b.y)};
    }
    on(svg, "pointerdown", event => {
      if (event.button !== 0 || pointers.size >= 2) return;
      pointers.set(event.pointerId, {x: event.clientX, y: event.clientY});
      if (pointers.size === 2) {
        for (const id of pointers.keys()) svg.setPointerCapture(id);
        pinch = touchPair();
        moved = true;
        drag = null;
        return;
      }
      drag = {id:event.pointerId, x:event.clientX, y:event.clientY, ox:offsetX, oy:offsetY,
        orbit: is3D && !panTool && !event.shiftKey, yaw, pitch};
      moved = false;
    });
    on(svg, "pointermove", event => {
      if (pointers.has(event.pointerId)) pointers.set(event.pointerId, {x: event.clientX, y: event.clientY});
      if (pinch && pointers.size === 2) {
        const next = touchPair();
        offsetX += next.x - pinch.x;
        offsetY += next.y - pinch.y;
        if (pinch.distance > 2) scale(next.distance / pinch.distance, next.x, next.y);
        pinch = next;
        return;
      }
      if (!drag || drag.id !== event.pointerId) {
        if (event.pointerType !== "touch") tip(event.target.closest("[data-point]"));
        return;
      }
      const dx = event.clientX - drag.x, dy = event.clientY - drag.y;
      if (!moved && Math.hypot(dx,dy) < 4) return;
      moved = true;
      svg.setPointerCapture(event.pointerId);
      svg.classList.add("dragging");
      if (drag.orbit) {
        rotate(drag.yaw + dx * .009, drag.pitch - dy * .009);
      } else {
        offsetX = drag.ox + dx;
        offsetY = drag.oy + dy;
        transform();
      }
    });
    const stop = event => {
      if (event.type === "lostpointercapture" && event.target !== svg) return;
      const reorder = drag?.orbit && moved && !rotationFrame;
      pointers.delete(event.pointerId);
      pinch = null;
      drag = null;
      svg.classList.remove("dragging");
      if (reorder) orderByDepth();
    };
    for (const type of ["pointerup","pointercancel","lostpointercapture"]) on(svg, type, stop);
    on(svg, "pointerleave", event => { tooltip.hidden = true; if (!moved) stop(event); });
    on(svg, "wheel", event => {
      if (!event.deltaY || event.metaKey) return;
      event.preventDefault();
      const rect = svg.getBoundingClientRect();
      scale(Math.exp(-Math.sign(event.deltaY)*0.16), event.clientX - rect.left, event.clientY - rect.top);
    }, {passive:false});
    on(svg, "click", event => {
      if (moved) { moved = false; return; }
      const point = event.target.closest("[data-point]");
      if (point) choose(point.dataset.point);
      else if (selected) action("close");
    });
    on(svg, "focusin", event => {
      const point = event.target.closest("[data-point]");
      if (!point) return;
      const p = positions.get(point.dataset.point);
      if (p.x * zoom + offsetX < 0 || p.x * zoom + offsetX > width ||
          p.y * zoom + offsetY < 0 || p.y * zoom + offsetY > height) center(point.dataset.point);
      tip(point);
    });
    on(svg, "focusout", () => { tooltip.hidden = true; });
    on(svg, "keydown", event => {
      const point = event.target.closest("[data-point]");
      if (!point) return;
      const code = point.dataset.point;
      if (["Enter"," "].includes(event.key)) choose(code, true);
      else if (event.key === "+" || event.key === "=") scale(1.35);
      else if (event.key === "-") scale(1 / 1.35);
      else if (event.key === "Home") {
        if (is3D) rotate(0, 0);
        fit();
      }
      else if (is3D && event.shiftKey && event.key.startsWith("Arrow")) {
        turn(turns[event.key.slice(5).toLowerCase()]);
      }
      else if (event.key.startsWith("Arrow")) {
        const step = ["ArrowDown","ArrowRight"].includes(event.key) ? 1 : -1;
        const points = [...world.querySelectorAll("[data-point]")];
        const next = points[(points.indexOf(point) + step + points.length) % points.length];
        point.setAttribute("tabindex","-1");
        next.setAttribute("tabindex","0");
        next.focus({preventScroll:true});
      } else return;
      event.preventDefault();
    });

    syncView();
    if (grades.includes(params.get("classe"))) grade.value = params.get("classe");
    if (Object.hasOwn(subjects, params.get("subject"))) {
      for (const input of subjectsInputs) input.checked = input.value === params.get("subject");
    }
    if (selected && Object.hasOwn(nodes, selected)) choose(selected);
    else { selected = null; redraw(); }
    const observer = new ResizeObserver(() => {
      if (width === svg.clientWidth && height === svg.clientHeight) return;
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => { fit(); redraw(); });
    });
    observer.observe(svg);
    return () => {
      cancelAnimationFrame(frame);
      cancelAnimationFrame(rotationFrame);
      pointers.clear();
      observer.disconnect();
      if (stage.open) expand(false);
      listener.abort();
      world.replaceChildren();
      detail.replaceChildren();
      matches.replaceChildren();
      matches.hidden = panel.hidden = tooltip.hidden = true;
      body.classList.remove("has-selection");
      get(".graph-hint").textContent = defaultHint;
      form.reset();
    };
  }

  window.MekalioMap={mount, mountV2};
  function initAdmin(){
    document.querySelectorAll("[data-knowledge-admin]").forEach(root=>{
      if(root.dataset.ready)return;
      root._source=root.querySelector("script");
      const data=JSON.parse(root._source.textContent);
      if (data.version === 2) {
        root._releaseMap = mountV2(root, data);
        root.dataset.ready = "true";
        return;
      }
      const frame=document.getElementById("knowledge-details");
      const urlFor=(id,grade)=>{
        const url=new URL(window.location.href);
        url.search="";
        if(grade)url.searchParams.set("classe",grade);
        url.searchParams.set("unite",id);
        url.hash="fiche";
        return url.href;
      };
      if(frame)frame.hidden=location.hash!=="#fiche";
      mount(root,{...data,focusOnLoad:new URL(location.href).searchParams.has("unite"),link:urlFor,
        open(id){
          if(!frame||data.selected!==id)return false;
          frame.hidden=false;
          frame.querySelector("#fiche")?.scrollIntoView({block:"start"});
          return true;
        },
        select(){if(frame)frame.hidden=true;}});
      root.dataset.ready="true";
    });
  }
  document.addEventListener("turbo:load",initAdmin);
  document.addEventListener("turbo:before-cache",()=>{
    for(const root of document.querySelectorAll("[data-knowledge-admin]")){
      root.classList.remove("km-expanded");
      root._releaseMap?.();
      delete root._releaseMap;
      delete root.dataset.ready;
      if (root.hasAttribute("data-knowledge-v2")) continue;
      if(root._source)root.replaceChildren(root._source);
      const frame=document.getElementById("knowledge-details");
      if(frame)frame.hidden=false;
    }
  });
  if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",initAdmin);
  else initAdmin();
})();
