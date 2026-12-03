// Builds the Cabin Keeper logo (the hanging inn sign: CABIN on a short board, KEEPER on a wider one under it, snow and icicles)
// as pixel art in an SVG. Every pixel is a rect, merged into runs; outlines and the drop shadow are worked out from the pixels.
//   node marketing/source/logo.mjs cabin-logo.svg
import fs from 'fs';
const C = { k:'#2E1E1A', cr:'#FFF1DC', ch:'#FFFBF2', am:'#FFC983', ad:'#E8A05A', sn:'#F7FBFF', ss:'#C9D6E6', w:'#8A5A3C', wd:'#5E3A27', wdd:'#4A2C20',
  y:'#FFC36B', yh:'#FFE7A8', ir:'#5B4640', sky:'#1A2340', sky2:'#2B3A60', sm:'#E8E2DA', st:'#FFF1DC', fl:'#FF9A3C', rf:'#B5603A', rh:'#D9824B' };
const FONT = {
 C:['.####.','##..##','##....','##....','##....','##..##','.####.'],
 B:['#####.','##..##','##..##','#####.','##..##','##..##','#####.'],
 I:['######','..##..','..##..','..##..','..##..','..##..','######'],
 N:['##...##','###..##','####.##','##.####','##..###','##...##','##...##'],
 K:['##..##','##.##.','####..','###...','####..','##.##.','##..##'],
 E:['######','##....','##....','#####.','##....','##....','######'],
 P:['#####.','##..##','##..##','#####.','##....','##....','##....'],
 R:['#####.','##..##','##..##','#####.','####..','##.##.','##..##'],
 A:['.####.','##..##','##..##','######','##..##','##..##','##..##'],
};
class Px { constructor(){ this.m = new Map(); this.soft = new Map(); this.noOutline = new Set(); }
  set(x,y,c,{soft=false}={}){ (soft?this.soft:this.m).set(x+','+y,c); }
  get(x,y){ return this.m.get(x+','+y); }
  rect(x,y,w,h,c){ for(let i=0;i<w;i++) for(let j=0;j<h;j++) this.set(x+i,y+j,c); }
  // a word in the pixel font, two-tone fill (top rows lighter); returns width
  word(s,x,y,col,hi,gap=2,{snow=false}={}){ let cx=x; for(const ch of s){ if(ch===' '){cx+=4;continue;} const g=FONT[ch]; const w=g[0].length;
      const tops={}; g.forEach((row,j)=>[...row].forEach((v,i)=>{ if(v==='#'){ this.set(cx+i,y+j, j<2?hi:col); if(tops[i]===undefined) tops[i]=j; } }));
      if(snow) for(const i in tops){ this.set(cx+ +i, y+tops[i]-1, C.sn); if((cx+ +i)%3===0) this.set(cx+ +i,y+tops[i]-2,C.sn); }
      cx+=w+gap; } return cx-x-gap; }
  wordW(s,gap=2){ let w=0; for(const ch of s) w += ch===' '?4:FONT[ch][0].length+gap; return w-gap; }
  svg(scale=8, {pad=3, glows=[]}={}){
    const pts=[...this.m.keys()].map(k=>k.split(',').map(Number)).concat([...this.soft.keys()].map(k=>k.split(',').map(Number)));
    const xs=pts.map(p=>p[0]), ys=pts.map(p=>p[1]); const x0=Math.min(...xs)-pad, y0=Math.min(...ys)-pad, x1=Math.max(...xs)+pad+1, y1=Math.max(...ys)+pad+2;
    const layers=[]; let cur=null; const L=()=>{ cur=new Map(); layers.push(cur); }; const R=(x,y,c,o)=>cur.set(x+','+y,[x,y,c,o||1]);
    const filled=k=>this.m.has(k);
    const ol=new Set(); for(const k of this.m.keys()){ const [x,y]=k.split(',').map(Number);
      for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){ const n=(x+dx)+','+(y+dy); if(!filled(n)) ol.add(n); } }
    L(); for(const k of new Set([...ol,...this.m.keys()])){ const [x,y]=k.split(',').map(Number); const n=x+','+(y+1); if(!filled(n)&&!ol.has(n)) R(x,y+1,'#120A08',.55); }
    L(); for(const k of ol){ const [x,y]=k.split(',').map(Number); R(x,y,'#2E1E1A'); }
    L(); for(const [k,c] of this.m){ const [x,y]=k.split(',').map(Number); R(x,y,c); }
    let r='';
    for(const lay of layers){ const px=[...lay.values()].sort((a,b)=>a[1]-b[1]||a[0]-b[0]); let i=0;
      while(i<px.length){ const [x,y,c,o]=px[i]; let j=i+1; while(j<px.length&&px[j][1]===y&&px[j][0]===x+(j-i)&&px[j][2]===c&&px[j][3]===o) j++;
        r+=`<rect x="${x}" y="${y}" width="${j-i}" height="1" fill="${c}"${o<1?` opacity="${o}"`:''}/>`; i=j; } }
    return `<svg viewBox="${x0} ${y0} ${x1-x0} ${y1-y0}" shape-rendering="crispEdges" xmlns="http://www.w3.org/2000/svg">${r}</svg>`;
  }
}

const IRON='#4B3A35', IRON_L='#7A6560';
const bracket=(p,x0,x1,y)=>{ p.rect(x0,y,x1-x0,2,IRON); p.rect(x0,y,x1-x0,1,IRON_L); p.set(x1,y-1,IRON); p.set(x1+1,y-2,IRON); p.set(x1,y-3,IRON); p.set(x1-1,y-2,IRON);
  for(let i=0;i<4;i++) p.set(x0+2+i, y+2+i, IRON); };   // diagonal brace
const chain=(p,x,y0,y1)=>{ for(let y=y0;y<y1;y++) p.set(x,y, y%2?IRON:IRON_L); };
const board=(p,x,y,W,H,{wood=C.w,dark=C.wd,planks=[]}={})=>{ p.rect(x,y,W,H,wood); for(const py of planks) for(let i=0;i<W;i++) p.set(x+i,y+py,dark);
  for(let j=0;j<H;j++){ p.set(x,y+j,dark); p.set(x+W-1,y+j,dark); } for(let i=0;i<W;i++) p.set(x+i,y+H-1,dark); for(let i=1;i<W-1;i++) p.set(x+i,y,'#A87650'); };
const snowTop=(p,x,y,W,drips=[])=>{ for(let i=-1;i<=W;i++){ p.set(x+i,y,C.sn); if(i%5===1||i%7===3) p.set(x+i,y-1,C.sn); } for(const d of drips){ p.set(x+d,y+1,C.ss); } };
const icicles=(p,x,y,W)=>{ for(let i=2;i<W-2;i+=4){ const h=1+(i*7)%3; for(let j=0;j<h;j++) p.set(x+i,y+j,j===0?C.sn:C.ss); } };
const lantern=(p,lx,y)=>{ p.set(lx,y,IRON); p.set(lx,y+1,IRON); p.rect(lx-2,y+2,5,1,C.wdd); p.rect(lx-2,y+3,5,5,C.y); p.set(lx,y+5,C.fl); p.set(lx,y+4,C.yh); p.set(lx-1,y+3,C.yh); p.rect(lx-2,y+8,5,1,C.wdd); return [lx+.5,y+5.5]; };
const center=(p,s,W,x0=0)=>Math.round(x0+(W-p.wordW(s))/2);


// B3. two boards: CABIN on top, KEEPER hanging under it
{ const p=new Px(); const W=40, W2=52; bracket(p,1,W2+1,0); chain(p,10,2,7); chain(p,W2-11,2,7);
  const x1=(W2-W)/2|0; board(p,x1,7,W,12); snowTop(p,x1,6,W,[8,27]); p.word('CABIN',center(p,'CABIN',W,x1),9,C.cr,C.ch);
  chain(p,x1+4,19,22); chain(p,x1+W-5,19,22); board(p,0,22,W2,14); snowTop(p,0,21,W2,[14,40]); p.word('KEEPER',center(p,'KEEPER',W2),25,C.am,C.yh); icicles(p,0,36,W2);
  fs.writeFileSync(process.argv[2], p.svg(8,{pad:1}).replace('<svg ', '<svg role="img" aria-label="Cabin Keeper" ')); }
