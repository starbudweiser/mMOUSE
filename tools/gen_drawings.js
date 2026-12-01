// Transforme tools/drawings.js (SVG compact) en Resources/drawings.json : chaque pièce devient un tracé, lu par Drawings.swift.
const fs=require('fs'),path=require('path'),{SHAPES,MODELS}=require('./drawings.js');
const K=.5523,n=v=>Math.round(v*100)/100;
const rect=(x,y,w,h,r)=>{r=Math.min(r,w/2,h/2);const c=r*(1-K),a=x+w,b=y+h;
 return `M${n(x+r)} ${y}L${n(a-r)} ${y}C${n(a-c)} ${y} ${a} ${n(y+c)} ${a} ${n(y+r)}L${a} ${n(b-r)}C${a} ${n(b-c)} ${n(a-c)} ${b} ${n(a-r)} ${b}L${n(x+r)} ${b}C${n(x+c)} ${b} ${x} ${n(b-c)} ${x} ${n(b-r)}L${x} ${n(y+r)}C${x} ${n(y+c)} ${n(x+c)} ${y} ${n(x+r)} ${y}Z`};
function elements(svg){const out=[];let cls=null,rot=null;
 for(const [tag,close,name,attrs] of svg.matchAll(/<(\/?)(\w+)([^>]*?)\/?>/g)){
  const at=Object.fromEntries([...attrs.matchAll(/([\w-]+)="([^"]*)"/g)].map(m=>[m[1],m[2]]));
  if(name==='g'){if(close){cls=null;rot=null}else{cls=at.class||cls;const m=(at.transform||'').match(/rotate\(([\d.-]+) ([\d.]+) ([\d.]+)\)/);if(m)rot=m.slice(1).map(Number)}continue}
  let d=at.d;
  if(name==='rect')d=rect(+at.x,+at.y,+at.width,+at.height,+(at.rx||0));
  if(name==='circle')d=rect(+at.cx-+at.r,+at.cy-+at.r,2*at.r,2*at.r,+at.r);
  if(d)out.push({c:at.class||cls||(name==='circle'?'dot':'part'),d,...(rot?{rot}:{})})}
 return out}
const bars=(p,step)=>{const m=p.match(/x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)"/);if(!m)return;const [x,y,w,h]=m.slice(1).map(Number);let d='';for(let k=y+step;k<y+h-1;k+=step)d+=`M${n(x+3)} ${n(k)}h${n(w-6)}`;return d};
// Nom affiché d'un repère (clé de L10n) : « spot.<identifiant> », sauf bouton du dessus.
const label=(d,id)=>({'me-dw':{dpi:'spot.dpi'},pop:{dpi:'spot.emoji'},sniper:{dpi:'spot.dpip',dpi2:'spot.dpim'},orb:{bwd:'spot.smallLeft',fwd:'spot.smallRight'}}[d]||{})[id]||(id==='dpi'?'spot.top':/^g\d+$/.test(id)?'spot.grid':'spot.'+id);
const one=model=>d=>({id:d.id,name:d.name,model,signals:d.signals||{},top:elements(d.top),side:elements(d.side),
 spots:d.spots.map(s=>({id:s.id,label:label(d.id,s.id),v:s.v,x:n(s.x),y:n(s.y),part:s.p?elements(s.p):[],...(s.share?{share:s.share}:{}),...(s.p&&(s.id==='mc'||s.id==='wp')?{ridges:bars(s.p,s.id==='mc'?5:4)}:{}),...(s.grid?{grid:true}:{})}))});
const all={drawings:[...MODELS.map(one(true)),...SHAPES.map(one(false))]};
fs.writeFileSync(path.join(__dirname,'..','Resources','drawings.json'),JSON.stringify(all)+'\n');
console.log(all.drawings.map(d=>`${d.id}:${d.spots.length}`).join(' '));
