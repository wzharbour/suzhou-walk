"use strict";
(() => {
    const $ = s => document.querySelector(s);
    const root = $("main"), canvas = $("canvas"), ctx = canvas.getContext("2d");
    const panel = $(".panel"), markers = $(".marks");
    const sites = JSON.parse($("#place-data").textContent);
    const atlases = JSON.parse($("#atlas-data").textContent);
    const periods = ["历代","唐","北宋","南宋","元","明","清"];
    const palette = {
        水墨: {ground:"#e9e6d7",building:"#cccbbf",outline:"#999c92",park:"#bccbb4",water:"#a6c1b9",casing:"#b4b5a6",road:"#f6f3e6",text:"#526356",route:"#a44c32"},
        科幻: {ground:"#142035",building:"#243650",outline:"#465d82",park:"#174449",water:"#144473",casing:"#32768b",road:"#3c657e",text:"#9fdbde",route:"#74fbe5"},
        写实: {ground:"#e4e5e2",building:"#d7d2c9",outline:"#bab5ad",park:"#abd69c",water:"#8ccee8",casing:"#d6b98f",road:"#fff9e6",text:"#4c5860",route:"#267bc1"}
    };
    const uid = () => globalThis.crypto?.randomUUID?.() || String(Date.now()) + "-" + Math.random().toString(36).slice(2);
    const key = "suzhou-map-preview-v2";
    let data;
    try { data = JSON.parse(localStorage.getItem(key)); } catch {}
    if (!data?.routes?.length) data={routes:[{id:uid(),name:"苏州漫步",stops:[]}],active:"",notes:{},art:"水墨",period:"历代"};
    if (!data.routes.some(r=>r.id===data.active)) data.active=data.routes[0].id;
    const current = () => data.routes.find(r=>r.id===data.active);
    const save = () => { try { localStorage.setItem(key,JSON.stringify(data)); } catch { say("浏览器未能保存这次修改。"); } };
    const node=(tag,text,cls)=>Object.assign(document.createElement(tag),{textContent:text||"",className:cls||""});
    const button=(text,fn,cls)=>{const n=node("button",text,cls);n.type="button";n.onclick=fn;return n;};
    const link=(text,url)=>{const a=node("a",text);a.href=url;a.target="_blank";a.rel="noopener";return a;};
    let noticeTimer;
    function say(text){$(".notice").textContent=text;clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>$(".notice").textContent="",5500);}
    const anchor=[120.6125,31.308], lonScale=111320*Math.cos(anchor[1]*Math.PI/180);
    const meters=([x,y])=>[(x-anchor[0])*lonScale,(anchor[1]-y)*111320];
    const degrees=([x,y])=>[anchor[0]+x/lonScale,anchor[1]-y/111320];
    const curtain=node("div"),oldMap=node("img"),divider=node("div"),rail=node("div");
    curtain.style.cssText="position:absolute;inset:0;background:#24291f;overflow:hidden;display:none";
    oldMap.style.cssText="width:100%;height:100%;object-fit:contain";
    divider.style.cssText="position:absolute;top:0;bottom:0;width:2px;background:white;pointer-events:none;display:none";
    rail.style.cssText="position:absolute;bottom:92px;left:16px;width:min(290px,calc(100% - 32px));padding:7px 12px;background:var(--panel);border-radius:10px;display:none";
    const range=node("input");range.type="range";range.min=10;range.max=90;range.value=48;range.setAttribute("aria-label","古图展示宽度");range.style.width="100%";
    const credit=node("small"),sourceBox=node("div");rail.append(credit,range,sourceBox);
    curtain.append(oldMap);markers.after(curtain,divider,rail);
    let comparing=false;
    function updateCurtain(){
        const a=atlases[data.period],on=comparing&&!!a;
        for(const n of [curtain,divider,rail])n.style.display=on?"block":"none";
        if(!on)return;
        if(oldMap.getAttribute("src")!==a.image)oldMap.src=a.image;
        oldMap.alt=a.title;curtain.style.clipPath="inset(0 "+(100-range.value)+"% 0 0)";divider.style.left=range.value+"%";
        credit.textContent=a.title+" · 原幅对读";sourceBox.replaceChildren(link(a.credit+" · 图源",a.source));
        if(a.license)sourceBox.append(" · ",link("CC BY 2.0",a.license));
    }
    range.oninput=updateCurtain;
    const shapes=JSON.parse($("#geodata").textContent).map(([kind,name,coords])=>{
        const points=coords.map(meters);
        let west=Infinity,east=-Infinity,top=Infinity,bottom=-Infinity;
        for(const [x,y] of points){west=Math.min(west,x);east=Math.max(east,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
        return {kind,name,points,west,east,top,bottom};
    });
    const rank=k=>k==="park"?0:k==="water"?1:k==="building"?2:3;
    shapes.sort((a,b)=>rank(a.kind)-rank(b.kind));
    const major=k=>["trunk","primary","secondary","tertiary"].includes(k);
    const story=p=>p?.stories?.find(s=>s.period===data.period);
    const visible=()=>sites.filter(p=>data.period==="历代"||story(p));
    const stopOf=p=>({id:p.id,name:p.name,coord:[p.longitude,p.latitude]});
    const landmarkImages={
        yunyan:"../ios/SuzhouWalk/Assets.xcassets/TigerHillPin.imageset/view.png",
        panmen:"../ios/SuzhouWalk/Assets.xcassets/PanGatePin.imageset/view.png"
    };
    const sceneTitle={"历代":"苏州古城","唐":"唐 · 苏州","北宋":"北宋 · 苏州","南宋":"南宋 · 平江","元":"元 · 苏州","明":"明 · 苏州府","清":"清 · 苏州府"};
    let zoom=1,center=[0,0],page="",selection=null,fix=null,w=1,h=1;
    const scale=()=>Math.min(w/5500,h/5400)*zoom;
    function screen(p){return [(p[0]-center[0])*scale()+w/2,(p[1]-center[1])*scale()+h/2];}
    function world(x,y){return [(x-w/2)/scale()+center[0],(y-h/2)/scale()+center[1]];}
    function path(points,close=false){
        ctx.beginPath();points.forEach(([x,y],i)=>i?ctx.lineTo(x,y):ctx.moveTo(x,y));if(close)ctx.closePath();
    }
    function draw(){
        w=canvas.clientWidth;h=canvas.clientHeight;
        const d=Math.min(devicePixelRatio||1,2), nextW=Math.round(w*d), nextH=Math.round(h*d);
        if(canvas.width!==nextW||canvas.height!==nextH){canvas.width=nextW;canvas.height=nextH;}
        ctx.setTransform(d,0,0,d,0,0);const c=palette[data.art];
        root.dataset.art=data.art;ctx.fillStyle=c.ground;ctx.fillRect(0,0,w,h);
        ctx.lineJoin="round";ctx.lineCap="round";
        const [left,top]=world(0,0),[right,bottom]=world(w,h),px=scale();
        const projected=shapes.filter(s=>{
            if(s.east<left||s.west>right||s.bottom<top||s.top>bottom)return false;
            if(s.kind==="building")return px>.32 && Math.max(s.east-s.west,s.bottom-s.top)*px>3;
            return px>.2||major(s.kind)||["channel","park","water","bridge","pedestrian","residential"].includes(s.kind);
        }).map(s=>({...s,xy:s.points.map(screen)}));
        for(const s of projected){
            const area=rank(s.kind)<3, broad=major(s.kind);
            path(s.xy,area);
            if(area){
                ctx.fillStyle=c[s.kind];ctx.fill();
                ctx.strokeStyle=c.outline;ctx.lineWidth=.6;ctx.stroke();
                if(s.kind==="water"&&data.art==="水墨"&&px>.45){
                    ctx.save();ctx.clip();ctx.strokeStyle="#798e865e";ctx.lineWidth=.65;
                    for(let y=0;y<h;y+=13){ctx.beginPath();ctx.moveTo(0,y);ctx.bezierCurveTo(w*.3,y+8,w*.6,y-7,w,y+2);ctx.stroke();}
                    ctx.restore();
                }
            } else if(s.kind==="channel"){
                ctx.strokeStyle=c.water;ctx.lineWidth=Math.max(2,8*px);ctx.stroke();
            } else if(s.kind==="bridge"){
                ctx.strokeStyle=data.art==="科幻"?"#88ead7":"#967650";ctx.lineWidth=Math.max(1.2,4*px);ctx.stroke();
            } else if(["footway","path","steps"].includes(s.kind)){
                ctx.strokeStyle=c.text;ctx.lineWidth=1;ctx.setLineDash([2,3]);ctx.stroke();ctx.setLineDash([]);
            } else {
                const width=Math.max(1,(broad?8:s.kind==="path"||s.kind==="footway"?1.6:4)*scale());
                ctx.lineWidth=width+1.4;ctx.strokeStyle=c.casing;ctx.stroke();
                ctx.lineWidth=width;ctx.strokeStyle=c.road;ctx.stroke();
            }
        }
        if(data.art==="科幻"){
            ctx.strokeStyle="#6bdfff20";ctx.lineWidth=.7;
            for(let x=0;x<w;x+=32){path([[x,0],[x,h]]);ctx.stroke();}
            for(let y=0;y<h;y+=32){path([[0,y],[w,y]]);ctx.stroke();}
        }else if(data.art==="水墨"){
            ctx.fillStyle="#3d473218";
            for(let i=0;i<w*h/70;i++)ctx.fillRect((i*997%10007)*w/10007,((i*i+163*i)%9967)*h/9967,1.5,.8);
        }
        const labels=[],names=new Set();ctx.font='12px "Microsoft YaHei",sans-serif';ctx.textAlign="center";
        const pins=listed().map(s=>screen(meters(s.coord)));
        for(const s of projected.filter(f=>f.name).sort((a,b)=>Number(major(b.kind))-Number(major(a.kind)))){
            if(names.has(s.name))continue;
            const [x,y]=s.xy[Math.floor(s.xy.length/2)];
            if(x<35||x>w-35||y<35||y>h-25||labels.some(p=>Math.abs(p[0]-x)<82&&Math.abs(p[1]-y)<27)||pins.some(p=>Math.abs(p[0]-x)<78&&Math.abs(p[1]-y)<24))continue;
            labels.push([x,y]);names.add(s.name);ctx.lineWidth=3;ctx.strokeStyle=c.ground;ctx.strokeText(s.name,x,y);ctx.fillStyle=c.text;ctx.fillText(s.name,x,y);
        }
        const stops=current().stops;
        if(stops.length>1){
            path(stops.map(p=>screen(meters(p.coord))));ctx.setLineDash([7,6]);ctx.strokeStyle=c.route;ctx.lineWidth=4;ctx.stroke();ctx.setLineDash([]);
        }
        if(fix){
            const [x,y]=screen(meters(fix));ctx.beginPath();ctx.arc(x,y,8,0,Math.PI*2);ctx.fillStyle="#2585d2";ctx.fill();ctx.strokeStyle="white";ctx.lineWidth=3;ctx.stroke();
        }
        markers.replaceChildren();
        for(const s of listed()){
            const [x,y]=screen(meters(s.coord));
            if(x<0||x>w||y<0||y>h)continue;
            const idx=stops.findIndex(t=>t.id===s.id), p=sites.find(t=>t.id===s.id);
            const b=button("",()=>openPoint(s),"pin");
            const title=story(p)?.label||s.name;
            if(idx<0 && landmarkImages[s.id]){
                const img=node("img");img.src=landmarkImages[s.id];img.alt="";img.style.cssText="width:48px;height:36px;object-fit:contain";b.append(img);
            }else b.append(node("b",idx<0?"⌖":String(idx+1)));
            if(px>.22||!pins.some(q=>q[0]!==x&&Math.abs(q[0]-x)<85&&Math.abs(q[1]-y)<32))b.append(node("span",title));
            b.setAttribute("aria-label",title);b.title=title;
            b.style.left=x+"px";b.style.top=y+"px";markers.append(b);
        }
        $(".maplabel strong").textContent=sceneTitle[data.period];
        $(".maplabel small").textContent=visible().length+" 处访古地点 · 今址对照";
        const distance=[5,10,20,50,100,200,500,1000,2000].filter(m=>m*px<=80).pop()||5;
        $("#scale").textContent=distance>=1000?(distance/1000)+" 公里":distance+" 米";
        $("#scale").style.width=(distance*px)+"px";
        $("#route").textContent=current().name+" · "+stops.length+" 站";
        $("#atlas").hidden=!atlases[data.period]&&data.period!=="清";
        $("#atlas").textContent=comparing&&atlases[data.period]?"收起古图":"古今对照";
        updateCurtain();
    }
    function listed(){
        const items=new Map();
        for(const p of visible().map(stopOf).concat(current().stops,Object.values(data.notes).map(n=>n.stop))) if(p)items.set(p.id,p);
        return [...items.values()];
    }
    function applyView(){draw(); if(page==="point") openPoint(selection); else if(page==="route") openRoute();else if(page==="atlas") showAtlas();else if(page==="index")openIndex();}
    function openIndex(){
        page="index";startPanel(data.period+" · 访古地点");
        for(const p of visible()){
            const d=node("div","","row");
            d.append(button(p.name,()=>{center=meters([p.longitude,p.latitude]);zoom=7;draw();openPoint(stopOf(p));}),node("p",story(p)?.headline||p.question));
            panel.append(d);
        }
    }
    function startPanel(title){
        panel.hidden=false;panel.replaceChildren(button("×",close,"close"),node("h2",title));
        panel.firstChild.setAttribute("aria-label","关闭面板");panel.scrollTop=0;
    }
    function close(){panel.hidden=true;page="";selection=null;}
    function actionRow(...items){const d=node("div","","actions");d.append(...items);panel.append(d);}
    function share(text){
        if(navigator.share){navigator.share({text}).catch(e=>{if(e.name!=="AbortError")say("系统分享未能打开。")});return;}
        if(navigator.clipboard){navigator.clipboard.writeText(text).then(()=>say("分享文字已复制")).catch(()=>shareField(text));}else shareField(text);
    }
    function shareField(text){const t=node("textarea");t.value=text;t.readOnly=true;panel.append(t);t.select();say("已选中分享文字，可复制。");}
    const mapLink=s=>"https://maps.apple.com/?ll="+s.coord[1]+","+s.coord[0];
    function openPoint(s){
        page="point";selection=s;startPanel(s.name);const p=sites.find(t=>t.id===s.id), st=story(p);
        panel.append(node("small",data.period+" · 地点内容"));
        if(p){
            if(landmarkImages[p.id]){
                const img=node("img");img.src=landmarkImages[p.id];img.alt=p.name+"、街坊民居与行人的意象模型";
                panel.append(img,node("small","意象模型 · iPhone 版可旋转查看"));
            }
            panel.append(node("h3",st?.headline||(data.period==="历代"?p.question:"本时期暂无收录史料")),node("p",st?.account||(data.period==="历代"?p.fieldNote:"")));
            for(const work of p.works.filter(t=>data.period==="历代"||t.era===data.period))panel.append(node("p","“"+work.excerpt+"”"),node("small",work.era+" · "+work.author+"《"+work.title+"》"));
            panel.append(link("史料出处",st?.source||p.historySource));
        } else panel.append(node("p","自选地点 · "+s.coord[1].toFixed(5)+"°, "+s.coord[0].toFixed(5)+"°"));
        const idx=current().stops.findIndex(t=>t.id===s.id);
        actionRow(button(idx<0?"加入当前路线":"移出当前路线",()=>{if(idx<0)current().stops.push(s);else current().stops.splice(idx,1);save();draw();openPoint(s);},"primary"),button("分享地点",()=>share([s.name,st?.headline,data.notes[s.id]?.rating?data.notes[s.id].rating+" 星":"",data.notes[s.id]?.text,mapLink(s)].filter(Boolean).join("\n"))));
        const note=data.notes[s.id]||{rating:0,text:"",stop:s};
        const rating=node("select");["未评分","1 星","2 星","3 星","4 星","5 星"].forEach((t,i)=>rating.add(new Option(t,i)));rating.value=note.rating;
        const input=node("textarea");input.placeholder="记下现场见闻";input.value=note.text;input.rows=2;
        const record=()=>{note.rating=Number(rating.value);note.text=input.value;if(note.rating||note.text)data.notes[s.id]=note;else delete data.notes[s.id];save();draw();};
        rating.onchange=record;input.oninput=record;
        const label=node("label","我的评价　");label.append(rating);const memo=node("label","现场记录");memo.append(input);panel.append(label,memo);
    }
    function openRoute(){
        page="route";startPanel("我的路线");const r=current(), choose=node("select");
        data.routes.forEach(x=>choose.add(new Option(x.name,x.id)));choose.value=r.id;choose.setAttribute("aria-label","当前路线");
        choose.onchange=()=>{data.active=choose.value;save();draw();openRoute();};panel.append(choose);
        const newName=node("input");newName.placeholder="新路线名称";newName.setAttribute("aria-label","新路线名称");
        const add=()=>{if(!newName.value.trim())return newName.focus();const n={id:uid(),name:newName.value.trim(),stops:[]};data.routes.push(n);data.active=n.id;save();draw();openRoute();};
        const details=node("details"),title=node("summary","新建路线");details.append(title,newName,button("创建",add));panel.append(details);
        const themes=node("details");themes.append(node("summary","从主题路线开始"));
        for(const {name,ids} of JSON.parse($("#route-data").textContent)){
            const stops=ids.map(id=>stopOf(sites.find(p=>p.id===id)));
            themes.append(button(name,()=>{const route={id:uid(),name,stops};data.routes.push(route);data.active=route.id;save();draw();openRoute();}),node("small",stops.map(s=>s.name).join(" → ")));
        }
        panel.append(themes);
        panel.append(node("h3","途经顺序"));
        r.stops.forEach((s,i)=>{
            const d=node("div","","row"), p=sites.find(t=>t.id===s.id);
            d.append(button((i+1)+" · "+s.name,()=>openPoint(s)),node("p",story(p)?.headline||(p&&data.period==="历代"?p.question:data.notes[s.id]?.text||"自选途经点")));
            const move=(by)=>{const t=r.stops.splice(i,1)[0];r.stops.splice(i+by,0,t);save();draw();openRoute();};
            if(i)d.append(button("上移",()=>move(-1)));if(i<r.stops.length-1)d.append(button("下移",()=>move(1)));
            d.append(button("移除",()=>{r.stops.splice(i,1);save();draw();openRoute();}));panel.append(d);
        });
        panel.append(node("small",r.stops.length>1?"预览虚线表示途经顺序；iOS 端另行查询步行路段。":"在地图上点选地点，按顺序添加途经点。"));
        actionRow(button("去地图选点",close,"primary"));
        if(r.stops.length)panel.append(button("分享路线",()=>share(r.name+"\n"+r.stops.map((s,i)=>(i+1)+". "+s.name+" "+mapLink(s)).join("\n"))));
    }
    function showAtlas(){
        const a=atlases[data.period];if(!a&&data.period!=="清"){close();return;}
        page="atlas";startPanel(a?.title||"清代苏州府舆图");
        if(a){const img=node("img");img.src=a.image;img.alt=a.title;panel.append(img,link(a.credit+" · 图版来源",a.source));if(a.license)panel.append(node("br"),link("CC BY 2.0",a.license));}
        else panel.append(link("查看馆藏舆图","https://digitalatlas.asdc.sinica.edu.tw/map_detail.jsp?id=A104000067"));
    }
    for(const t of periods)$("#period").add(new Option(t,t));$("#period").value=data.period;$("#art").value=data.art;
    $("#period").onchange=e=>{data.period=e.target.value;save();applyView();};
    $("#art").onchange=e=>{data.art=e.target.value;save();applyView();};
    const limits=[meters([120.565,31.352]),meters([120.643,31.282])];
    function bounded([x,y]){
        return [Math.max(limits[0][0],Math.min(limits[1][0],x)),Math.max(limits[0][1],Math.min(limits[1][1],y))];
    }
    function magnify(f,x=w/2,y=h/2){
        const anchorPoint=world(x,y);
        zoom=Math.min(64,Math.max(.5,zoom*f));
        center=bounded([anchorPoint[0]-(x-w/2)/scale(),anchorPoint[1]-(y-h/2)/scale()]);
        draw();
    }
    $("#index").onclick=openIndex;
    $("#plus").onclick=()=>magnify(1.3);$("#minus").onclick=()=>magnify(1/1.3);$("#route").onclick=openRoute;
    $("#atlas").onclick=()=>{if(atlases[data.period]){close();comparing=!comparing;draw();}else showAtlas();};
    $("#home").onclick=()=>{center=[0,0];zoom=1;draw();};
    $("#extent").onchange=e=>{
        const [lon,lat,width,height]={
            city:[120.6125,31.308,5500,5400],shantang:[120.590,31.329,3350,3600],
            all:[120.604,31.317,7700,8100]
        }[e.target.value];
        center=meters([lon,lat]);zoom=Math.min(w/width,h/height)/Math.min(w/5500,h/5400);
        draw();e.target.value="";
    };
    $("#locate").onclick=()=>{
        if(!navigator.geolocation){say("此浏览器无法读取位置。");return;}
        say("正在读取当前位置…");navigator.geolocation.getCurrentPosition(pos=>{
            const lon=pos.coords.longitude,lat=pos.coords.latitude;
            if(lon<120.565||lon>120.643||lat<31.282||lat>31.352){say("当前位置在苏州预览范围以外。iPhone 版可浏览所在地的地图。");return;}
            fix=[lon,lat];center=meters(fix);zoom=6;draw();say("已定位到我的位置");
        },()=>say("无法取得位置，仍可浏览苏州或自定义路线。"),{timeout:10000});
    };
    let drag=null;
    canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId);drag={x:e.offsetX,y:e.offsetY,origin:center.slice(),moved:false};};
    canvas.onpointermove=e=>{
        if(!drag)return;const dx=e.offsetX-drag.x,dy=e.offsetY-drag.y;
        if(Math.hypot(dx,dy)>4)drag.moved=true;
        if(drag.moved){center=bounded([drag.origin[0]-dx/scale(),drag.origin[1]-dy/scale()]);draw();}
    };
    canvas.onpointercancel=()=>{drag=null;};
    canvas.onpointerup=e=>{
        if(!drag)return;const tap=!drag.moved;drag=null;if(!tap)return;
        const point=world(e.offsetX,e.offsetY),coord=degrees(point);
        let dist=38/scale(),label="";
        for(const s of shapes){if(!s.name)continue;for(const p of s.points){const d=Math.hypot(p[0]-point[0],p[1]-point[1]);if(d<dist){dist=d;label=s.name;}}}
        openPoint({id:uid(),name:label?label+"附近":"自选地点",coord});
    };
    canvas.onwheel=e=>{e.preventDefault();magnify(e.deltaY<0?1.12:1/1.12,e.offsetX,e.offsetY);};
    new ResizeObserver(draw).observe(canvas);draw();
})();
