// Schémas des souris, repère 323 × 210 par vue. Dessus : avant en haut. Côté pouce : avant à gauche.
// Source des dessins de l'appli : après une retouche, `node tools/gen_drawings.js` réécrit Resources/drawings.json.
// Dessins originaux et schématiques ; les noms de modèles sont ceux du commerce.
const P=d=>`<path d="${d}"/>`, R=(x,y,w,h,r)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}"/>`, C=(x,y,r)=>`<circle cx="${x}" cy="${y}" r="${r}"/>`;
const body=d=>`<path class="body" d="${d}"/>`, ln=d=>`<path class="ln" d="${d}"/>`;
const hbars=(x,y,w,h,s=5)=>{let d='';for(let k=y+s;k<y+h-1;k+=s)d+=`M${x+3} ${k}h${w-6}`;return ln(d)};
const S=(id,v,x,y,p='',share)=>({id,v,x,y,p,share});
// Commandes communes de la vue de dessus : clics, molette (x,y = centre), inclinaison.
const clics=(lx,rx,y)=>[S('lc','top',lx,y),S('rc','top',rx,y)];
const molette=(x,y,w=16,h=32)=>[S('mc','top',x,y,R(x-w/2,y-h/2,w,h,w/2))];
const ridges=(x,y,w=16,h=32)=>hbars(x-w/2,y-h/2,w,h);
const tilt=(x,y)=>[S('tl','top',x-13,y,P(`M${x-10} ${y-5}v10l-7-5z`)),S('tr','top',x+13,y,P(`M${x+10} ${y-5}v10l7-5z`))];
const pouce=(x1,y,w=30,h=10)=>[S('fwd','side',x1+w/2,y+h/2,R(x1,y,w,h,5)),S('bwd','side',x1+w+3+w/2,y+h/2,R(x1+w+3,y,w,h,5))];
// Molette latérale : deux commandes (+ à l'avant, − à l'arrière) sur la même pièce.
const laterale=(x,y,w,h)=>[S('wp','side',x+w*.28,y+h/2,R(x,y,w,h,8)),S('wm','side',x+w*.72,y+h/2,'','wp')];

const SIDE={
 droit:'M58 150C58 138 72 122 98 108C130 90 168 76 200 80C236 86 262 116 266 140C268 149 262 155 252 155H72C64 155 58 154 58 150Z',
 repose:'M56 148C58 136 74 124 96 112C128 94 166 72 198 74C234 80 262 112 266 140C268 150 260 156 248 156H70C62 156 55 153 56 148Z',
 symetrique:'M58 150C60 140 80 128 110 112C140 96 176 88 206 94C238 102 262 124 264 144C266 151 260 155 252 155H70C62 155 58 154 58 150Z',
 compacte:'M80 150C84 134 108 114 150 106C190 100 232 118 242 142C244 150 238 155 230 155H92C84 155 80 154 80 150Z',
 verticale:'M60 158C70 138 108 82 168 50C183 42 196 43 200 54C206 78 214 108 232 124C248 136 262 145 262 155C262 160 256 162 248 162H70C62 162 57 162 60 158Z',
 trackball:'M60 152C70 120 120 92 170 84C215 80 258 104 264 140C266 150 258 156 248 156H72C62 156 58 156 60 152Z',
 boule:'M58 150C60 136 84 122 120 118C152 112 200 108 232 118C256 126 266 138 266 148C266 154 260 156 252 156H72C64 156 58 154 58 150Z'};
const TOP={
 droit:'M158 12C186 12 206 30 208 62C210 92 214 110 214 138C214 176 188 198 160 198C132 198 112 180 112 150C112 128 120 108 116 84C112 46 128 12 158 12Z',
 repose:'M119 26C128 17 145 12 163 12C181 12 193 16 200 24C206 32 209 44 210 58C212 90 217 108 217 130C217 172 193 198 163 198C134 198 112 180 101 150C96 138 95 122 95 108C95 94 100 84 113 74C114 55 115 38 119 26Z',
 symetrique:'M161 12C188 12 203 30 203 60C203 85 198 100 200 125C202 165 186 198 161 198C136 198 120 165 122 125C124 100 119 85 119 60C119 30 134 12 161 12Z',
 compacte:'M161 30C186 30 200 52 200 82V138C200 168 183 188 161 188C139 188 122 168 122 138V82C122 52 136 30 161 30Z',
 verticale:'M170 16C196 28 208 68 208 108C208 160 190 196 160 196C132 196 114 168 116 128C118 88 136 44 150 26C156 18 163 14 170 16Z',
 trackball:'M150 18C188 14 214 40 216 92C218 142 200 196 168 196C140 196 128 182 112 172C90 158 86 130 96 108C105 90 117 82 122 58C128 34 136 20 150 18Z',
 boule:'M161 18C196 18 220 40 226 82C232 120 224 160 206 182C194 194 178 198 161 198C144 198 128 194 116 182C98 160 90 120 96 82C102 40 126 18 161 18Z',
 sniper:'M148 14H178C197 20 206 36 206 58L215 128C216 170 193 198 162 198C134 198 117 182 114 152L98 122C95 110 103 100 114 98L116 56C118 32 129 19 148 14Z'};

const M=(id,name,top,side,spots,signals)=>({id,name,top,side,spots,signals});
const standard=(y=52)=>[...clics(138,184,32),...molette(161,y)];

const SHAPES=[
 M('right','shape.right',body(TOP.droit)+ln('M161 12v24M117 100q44 14 94 0'),body(SIDE.droit)+ln('M72 144q90-22 186-6'),
  [...standard(),S('dpi','top',161,86,R(155,78,12,17,6)),...pouce(130,106)]),
 M('thumbrest','shape.thumbrest',body(TOP.repose)+ln('M163 12v22M116 36C116 100 118 150 163 178C196 162 204 100 200 30'),
  body(SIDE.repose)+ln('M84 140q70-16 172 4M96 150q60-10 130 0'),
  [...clics(138,188,32),...molette(163,50),...tilt(163,50),S('dpi','top',163,82,R(157,74,12,17,6)),
   ...laterale(140,91,34,19),...pouce(128,117,31,9)]),
 M('symmetric','shape.symmetric',body(TOP.symetrique)+ln('M161 12v24M121 94q40 14 80 0'),body(SIDE.symetrique)+ln('M74 146q92-18 180-2'),
  [...standard(),S('dpi','top',161,86,R(155,78,12,17,6)),...pouce(128,114)]),
 M('compact','shape.compact',body(TOP.compacte)+ln('M161 30v18M124 108q37 12 74 0'),body(SIDE.compacte)+ln('M94 146q70-14 142-2'),
  [...clics(140,182,52),...molette(161,64,14,28),...pouce(126,122,28,9)]),
 M('vertical','shape.vertical',body(TOP.verticale)+ln('M124 112C150 130 186 128 206 108M130 146q34 22 70 0M136 166q26 18 56 0'),
  body(SIDE.verticale)+ln('M150 140q50-6 96 12'),
  [...clics(150,196,52),S('mc','top',174,54,R(168,38,12,32,6)),S('dpi','top',182,88,C(182,88,6)),
   S('fwd','side',134,92,P('M110 106C126 86 146 68 170 61C180 70 179 80 170 85L122 110Z')),
   S('bwd','side',136,114,P('M108 115L170 90C166 106 150 120 130 125C118 128 107 124 108 115Z'))]),
 M('trackball','shape.trackball',body(TOP.trackball)+ln('M162 18v20'),body(SIDE.trackball),
  [...clics(142,190,38),...molette(162,58,14,28),S('ball','top',112,134,C(112,134,19)),...pouce(138,98,26,9)]),
 M('orb','shape.orb',body(TOP.boule)+ln('M146 22C142 44 124 58 120 84C116 112 118 132 100 146M176 22C180 44 198 58 202 84C206 112 204 132 222 146'),
  '<circle class="ball" cx="124" cy="118" r="30"/>'+body(SIDE.boule)+ln('M66 144q60-14 130-12q44 2 66 12'),
  [...clics(108,214,104),S('ball','top',161,92,C(161,92,29)),S('bwd','top',134,44,R(128,33,12,23,6)),S('fwd','top',188,44,R(182,33,12,23,6))]),
 M('sniper','shape.sniper',body(TOP.sniper)+ln('M162 14v22M126 56l6 96M198 56l-4 96'),body(SIDE.droit)+ln('M72 146q90-14 186-4'),
  [...standard(),...tilt(161,52),S('dpi','top',161,86,R(155,76,12,10,3)),S('dpi2','top',161,100,R(155,90,12,10,3)),...pouce(142,106),
   S('sn','side',116,124,R(104,116,24,15,5))]),
 M('six','shape.six',body(TOP.droit)+ln('M161 12v24M117 100q44 14 94 0'),body(SIDE.droit)+ln('M72 146q90-14 186-4'),
  [...standard(),...tilt(161,52),S('dpi','top',161,86,R(155,78,12,17,6)),
   ...Array.from({length:6},(_,i)=>({...S('g'+(i+1),'side',128+(i%3)*30+13,101+Math.floor(i/3)*17+7,R(128+(i%3)*30,101+Math.floor(i/3)*17,26,14,4)),grid:true}))]),
 M('grid','shape.grid',body(TOP.droit)+ln('M161 12v24M117 100q44 14 94 0'),body(SIDE.droit),
  [...standard(),...Array.from({length:12},(_,i)=>({...S('g'+(i+1),'side',126+(i%4)*22+9,96+Math.floor(i/4)*15+6,R(126+(i%4)*22,96+Math.floor(i/4)*15,19,12,3)),grid:true}))])];

const MODELS=[
 M('me-dw','ME_DW',body(TOP.repose)+ln('M163 12v22M122 29C135 20 150 17 163 17C180 17 192 21 197 28C202 60 202 90 198 112C192 145 180 172 163 178C146 172 132 155 124 128C117 104 116 70 122 29Z')+
   `<g class="deco">${R(154,66,18,42,9)}</g><rect x="162" y="88" width="3" height="12" rx="1.5" class="led"/>`,
  body(SIDE.repose)+ln('M62 146C92 124 112 118 128 112M110 134q60-10 120 4M114 141q55-8 112 4M120 148q48-6 100 3')+ln('M88 112q8-12 20-10'),
  [...clics(136,190,32),...molette(163,49,16,30),...tilt(163,49),S('dpi','top',163,76,R(158,70,10,13,5)),
   ...laterale(138,89,36,19),S('lat','side',187,98,R(180,92,14,13,4)),...pouce(126,115,34,8)],
  {'key:69:1048576':'tr','key:78:1048576':'tl','key:124:262144':'fwd','key:123:262144':'bwd','key:3:1310720':'lat','pan:1:0':'wp','pan:-1:0':'wm'}),
 M('lift','Logitech Lift',body(TOP.verticale)+ln('M122 108C148 128 188 126 207 102M118 132q40 34 88 0M124 152q36 30 76 0M134 172q26 18 54 0M150 26C146 60 134 84 122 108'),
  body(SIDE.verticale)+ln('M150 140q52-8 100 12M72 150q60-6 92 4'),
  [S('lc','top',150,56),S('rc','top',196,42),S('mc','top',176,52,`<g transform="rotate(14 176 52)">${R(170,35,12,34,6)}</g>`),S('dpi','top',186,88,C(186,88,6)),
   S('fwd','side',134,92,P('M110 106C126 86 146 68 170 61C180 70 179 80 170 85L122 110Z')),
   S('bwd','side',136,114,P('M108 115L170 90C166 106 150 120 130 125C118 128 107 124 108 115Z'))]),
 M('m850l','Logitech M850 L',body('M130 16C140 11 160 11 176 15C192 19 202 28 204 42C206 58 207 72 209 86C212 100 215 114 215 134C215 172 190 198 162 198C130 198 103 172 102 134C101 118 106 110 109 100C114 84 115 70 117 56C119 34 120 22 130 16Z')+
   ln('M161 12v20M109 108C132 97 188 97 210 108')+`<g class="deco">${R(150,32,22,62,11)}</g>`+C(161,100,1.5),
  body(SIDE.droit)+ln('M96 134q70-16 150 2M104 142q66-12 138 3M116 149q56-8 118 2'),
  [...clics(136,188,38),...molette(161,51,14,29),S('dpi','top',161,80,R(157,73,8,16,4)),...pouce(128,104,32,11)]),
 M('pop','Logitech POP Mouse',body('M161 20C190 20 209 44 209 76V134C209 166 188 190 161 190C134 190 113 166 113 134V76C113 44 132 20 161 20Z')+
   ln('M161 20v19M161 105v26')+`<g class="deco">${R(143,39,36,66,18)}</g>`,body(SIDE.compacte)+ln('M84 144q76-6 156 0'),
  [...clics(130,194,54),...molette(161,61,16,30),S('dpi','top',161,90,C(161,90,7))])];

module.exports={SHAPES,MODELS};
