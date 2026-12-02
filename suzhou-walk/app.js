"use strict";
const el = id => document.getElementById(id);
const storageKey = "suzhou-walk-v1";
let saved = {};
try { saved = JSON.parse(localStorage.getItem(storageKey)) || {}; } catch {}
let routeId = Object.hasOwn(routes, saved.route) ? saved.route : "lake";
let selected = 0;
function memory() {
  return saved[routeId] ??= { from:0, to:2, visits:{}, notes:{}, photos:{} };
}
function save(message = "") {
  try {
    localStorage.setItem(storageKey, JSON.stringify(saved));
    el("status").textContent = message;
  } catch {
    el("status").textContent = "浏览器暂时无法保存，当前记录仅在本页可见。";
  }
}
function draw() {
  const canvas = document.querySelector("canvas");
  const w = canvas.clientWidth, h = canvas.clientHeight;
  if (!w || !h) return;
  const scale = Math.min(devicePixelRatio || 1, 2);
  canvas.width = Math.round(w*scale); canvas.height = Math.round(h*scale);
  const ctx = canvas.getContext("2d");
  ctx.scale(w*scale/1000,h*scale/500);
  const lake = routeId === "lake";
  ctx.fillStyle = lake ? "#d5e3c5" : "#e7e4cb"; ctx.fillRect(0,0,1000,500);
  if (lake) {
    for(let i=0;i<19;i++) {
      ctx.beginPath(); ctx.ellipse(680,-180,155+i*31,120+i*14,-.32,0,Math.PI*2);
      ctx.lineWidth = i%4 ? 1 : 2; ctx.strokeStyle = "#a8bf99"; ctx.stroke();
    }
    const coast = new Path2D("M-50 413 Q120 310 250 325 T510 210 Q610 108 730 135 T1040 55");
    const water = new Path2D(coast); water.lineTo(1040,510); water.lineTo(-50,510); water.closePath();
    ctx.fillStyle="#b8dcd5"; ctx.fill(water); ctx.strokeStyle="#91c5bd"; ctx.lineWidth=3; ctx.stroke(coast);
    ctx.save();ctx.clip(water);ctx.strokeStyle="#a1cdc5";ctx.lineWidth=1.3;
    for(let y=100;y<500;y+=23) for(let x=(y%4)*20;x<1000;x+=98) {
      ctx.beginPath();ctx.moveTo(x,y);ctx.quadraticCurveTo(x+12,y-4,x+29,y);ctx.stroke();
    } ctx.restore();
  } else {
    ctx.save();ctx.translate(500,250);ctx.rotate(-.17);
    for(let y=-370;y<370;y+=54) for(let x=-600;x<600;x+=85) {
      ctx.fillStyle=(Math.abs(x+y)%5<2)?"#c9d6b8":"#d4d2ba";ctx.fillRect(x+(y%3)*8,y,66,37);
    }ctx.restore();
    const river = new Path2D("M-90 490 Q180 420 330 327 T590 195 Q790 128 1060 -32");
    ctx.strokeStyle="#92bdb4";ctx.lineWidth=35;ctx.stroke(river);ctx.strokeStyle="#b4d9d2";ctx.lineWidth=28;ctx.stroke(river);
  }
  const points = routes[routeId].stops;
  ctx.beginPath();points.forEach((s,i)=>i ? ctx.lineTo(s.x*10,s.y*5) : ctx.moveTo(s.x*10,s.y*5));
  ctx.strokeStyle="#fff8e5";ctx.lineWidth=9;ctx.stroke();
  ctx.lineWidth=4;ctx.strokeStyle="#ae5436";ctx.setLineDash([10,6]);ctx.stroke();ctx.setLineDash([]);
  ctx.font="italic 25px serif";ctx.fillStyle="#548a80";ctx.fillText(routes[routeId].water,660,410);
}
function renderStop() {
  const route = routes[routeId], stop = route.stops[selected], data = memory();
  el("ordinal").textContent = "沿途站点 · " + (selected+1) + " / " + route.stops.length;
  el("name").textContent=stop.name; el("desc").textContent=stop.desc;
  el("amap").href="https://uri.amap.com/search?"+new URLSearchParams({keyword:stop.query||stop.name,city:"苏州",view:"map",src:"suzhouwalk"});
  el("note").value=data.notes[stop.id] || "";
  el("check").textContent=data.visits[stop.id] ? "已打卡 ✓" : "我来过";
  el("check").setAttribute("aria-pressed",String(!!data.visits[stop.id]));
  el("photo").hidden=!data.photos[stop.id];
  if(data.photos[stop.id]) el("photo").src=data.photos[stop.id]; else el("photo").removeAttribute("src");
  [...el("pins").children].forEach((node,i)=>node.setAttribute("aria-pressed",String(i===selected)));
  el("status").textContent="";
}
function renderPlan() {
  const data=memory(), stops=routes[routeId].stops;
  el("from").replaceChildren(...stops.slice(0,-1).map((s,i)=>new Option(s.name,i)));
  el("to").replaceChildren(...stops.slice(data.from+1).map((s,i)=>new Option(s.name,data.from+i+1)));
  el("from").value=data.from; el("to").value=data.to;
  const included=stops.slice(data.from,data.to+1);
  el("summary").textContent="共 "+included.length+" 站";
  const count=document.createElement("small");
  count.textContent="已打卡 "+included.filter(s=>data.visits[s.id]).length+" 站";
  el("summary").append(count);
}
function renderRoute() {
  const route=routes[routeId];
  for(const id of Object.keys(routes)) el(id).setAttribute("aria-pressed",String(id===routeId));
  el("maptitle").textContent=route.title; el("source").href=route.source;
  el("pins").replaceChildren(...route.stops.map((s,i)=>{
    const pin=document.createElement("button"); pin.className="pin";
    pin.style.left=s.x+"%";pin.style.top=s.y+"%";
    const n=document.createElement("b"), label=document.createElement("span");
    n.textContent=i+1;label.textContent=s.name;pin.append(n,label);
    pin.onclick=()=>{selected=i;renderStop();};return pin;
  }));
  draw();renderStop();renderPlan();
}
for(const id of Object.keys(routes)) el(id).onclick=()=>{
  routeId=id;selected=0;saved.route=id;renderRoute();save();
};
el("from").onchange=()=>{
  const data=memory();data.from=Number(el("from").value);data.to=Math.max(data.to,data.from+1);renderPlan();save();
};
el("to").onchange=()=>{memory().to=Number(el("to").value);renderPlan();save();};
el("check").onclick=()=>{
  const id=routes[routeId].stops[selected].id;
  memory().visits[id]=!memory().visits[id];renderStop();renderPlan();save();
};
el("note").oninput=()=>{memory().notes[routes[routeId].stops[selected].id]=el("note").value;save("记录已保存");};
el("file").onchange=async event=>{
  const file=event.target.files[0], data=memory(), id=routes[routeId].stops[selected].id;
  event.target.value=""; if(!file) return;
  const url=URL.createObjectURL(file);
  try {
    const img=new Image();img.src=url;await img.decode();
    const ratio=Math.min(1,800/Math.max(img.width,img.height)), canvas=document.createElement("canvas");
    canvas.width=Math.max(1,Math.round(img.width*ratio));canvas.height=Math.max(1,Math.round(img.height*ratio));
    canvas.getContext("2d").drawImage(img,0,0,canvas.width,canvas.height);
    data.photos[id]=canvas.toDataURL("image/jpeg",.72);renderStop();save("实拍已保存到对应站点");
  }catch{el("status").textContent="这张图片无法读取，请尝试 JPG 或 PNG。";}
  finally{URL.revokeObjectURL(url);}
};
renderRoute();new ResizeObserver(draw).observe(el("map"));
