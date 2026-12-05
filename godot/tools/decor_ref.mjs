// Renders 1.0's decorating panel (its real CSS and markup, floor tab) for the UI parity check:
// node godot/tools/decor_ref.mjs <out.png>   (needs Chrome; fonts come from godot/assets/fonts)
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const L = fs.readFileSync(path.join(here, '../../cabin-keeper/cabin-keeper.html'), 'utf8').split(/\r?\n/);
const css = (a, b) => L.slice(a - 1, b).join('\n');
const fonts = pathToFileURL(path.join(here, '../assets/fonts')).href;
const face = (f, w, file) => `@font-face{font-family:"${f}";font-weight:${w};src:url("${fonts}/${file}")}`;
const opts = [['Oak boards', 'Wide oak boards, worn soft.', '#6b4423,#8a5a36'], ['Pale birch', 'Light, creamy boards.', '#B8935F,#C4A06C'], ['Dark walnut', 'Rich and dark.', '#4A2C1A,#55331F'],
  ['Painted checkerboard', 'Cream and sage squares.', '#E6DCC6,#6E8B5B', 'used'], ['Grey-washed planks', 'Boards washed silver-grey.', '#8A8276,#5A4634'], ['Cherry boards', 'Red-gold cherry boards.', '#8A4A2C,#3A1C10', 'try'],
  ['Reclaimed barnwood', 'Old barn boards, nail holes and all.', '#8E7458,#2A1E14'], ['Brick floor', 'Worn red brick in rows.', '#8A4430,#9C9080'], ['Terracotta tile', 'Square clay tiles.', '#B4643E,#B4A48C']];
const tabs = ['Walls', 'Floor', 'Furniture', 'Fabrics', 'Cabinets', 'Shelf', 'Rugs', 'Curtains'];
const chip = c => { const cs = c.split(','); return `linear-gradient(135deg, ${cs.map((x, i) => `${x} ${i * 100 / cs.length}% ${(i + 1) * 100 / cs.length}%`).join(', ')})`; };
const html = `<!DOCTYPE html><meta charset=utf-8><style>
${face('Silkscreen', 400, 'silkscreen-latin-400-normal.woff2')}${face('Nunito', 700, 'nunito-latin-700-normal.woff2')}${face('Nunito', 800, 'nunito-latin-800-normal.woff2')}
${css(8, 23)}
*{box-sizing:border-box} .fx{background:#3a2a20}
${css(477, 479)}${css(515, 522)}${css(584, 589)}${css(633, 635)}
${css(575, 600).split('\n').filter(l => /^\.gm\{|^  --flame|^  display:flex; flex-direction|^  background:radial|^  animation:fadein|^\.gcol/.test(l)).join('\n')}
${css(492, 500)}
.gkick::before,.gkick::after{content:"";flex:none;width:26px;height:2px;background:#FFC98A;box-shadow:0 1px 2px rgba(0,0,0,.6);opacity:.8}
${css(415, 426)}
.gm .shop{max-height:min(46vh,520px);margin:0;padding-right:12px}.gm .shop-item{border-bottom:1px solid rgba(255,246,232,.1);padding:calc(var(--u)*.65) 0}.gm .shop-item b{color:#FFF6E8;text-shadow:var(--glow)}.gm .shop-item small{color:#E6D6C2;text-shadow:var(--glow)}.gm .shop-item.owned b{color:#BFE3A8}
.gm .purse{background:none;padding:calc(var(--u)*.9) 0 0;margin:calc(var(--u)*1.2) 0 0;border-top:1px solid rgba(255,246,232,.14);border-radius:0;color:#E6D6C2;text-shadow:var(--glow)}.gm .purse b{color:#FFE3A3}
.gm.side{align-items:flex-end;padding-right:max(28px,calc(var(--u)*4));background:linear-gradient(90deg,rgba(14,9,7,0) 38%,rgba(14,9,7,.6) 56%,rgba(14,9,7,.86))}.gm.side .gcol{width:min(460px,100%)}.gm.side .gtitle{margin-bottom:calc(var(--u)*1.2)}
.gm .dtabs{flex-wrap:wrap;gap:calc(var(--u)*.5) calc(var(--u)*1.3)}.gm .dtabs .ttab{font-size:clamp(9.5px,calc(var(--u)*.78),13px);letter-spacing:.1em}.gm .ttabs{justify-content:center}
.gm .dshop{max-height:min(48vh,500px)}.gm .dshop .shop-item{justify-content:flex-start}.gm .dshop .dtxt{flex:1;min-width:0}.gm .dshop .shop-item.dtry:not(.owned) b::after{content:' · trying it';color:#FFC98A;font-weight:700}
.dchip{flex:none;width:34px;height:34px;border-radius:7px;box-shadow:inset 0 0 0 1.5px rgba(255,246,232,.28),0 2px 6px rgba(0,0,0,.4)}
.gm .shop-item.owned .buy{background:none;box-shadow:none;color:#BFE3A8;text-shadow:var(--glow)}.gm .buy:disabled{background:rgba(255,246,232,.07)}
.gbtns{display:flex;flex-direction:column;align-items:center;gap:calc(var(--u)*.35);margin-top:calc(var(--u)*2.2)}
html,body{margin:0;height:100%;overflow:hidden;font-family:var(--f-ui)} .screen{position:fixed;inset:0}
</style><body class="fx"><div class="screen gm side"><div class="gcol"><div class="gkick">Decorate the cabin</div><h2 class="gtitle">Floor</h2>
<div class="ttabs dtabs">${tabs.map(t => `<button class="ttab" aria-selected="${t === 'Floor'}">${t}</button>`).join('')}</div>
<div class="purse"><span>Point at a finish to try it on the cabin.</span><span>Coins<b>137</b></span></div>
<div class="shop dshop">${opts.map(o => `<div class="shop-item${o[3] === 'used' ? ' owned' : ''}${o[3] === 'try' ? ' dtry' : ''}"><span class="dchip" style="background:${chip(o[2])}"></span><div class="dtxt"><b>${o[0]}</b><small>${o[1]}</small></div><button class="buy" ${o[3] === 'used' ? 'disabled' : ''}>${o[3] === 'used' ? 'In use' : o[3] === 'try' ? '35 coins' : 'Use'}</button></div>`).join('')}</div>
<div class="gbtns"><button class="tbtn primary">Done</button></div></div></div>`;
const out = path.resolve(process.argv[2] || 'decor_ref.png');
const f = out + '.html';
fs.writeFileSync(f, html);
const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'].find(fs.existsSync);
execFileSync(chrome, ['--headless=new', '--hide-scrollbars', `--screenshot=${out}`, '--window-size=1280,720', '--allow-file-access-from-files', pathToFileURL(f).href]);
fs.unlinkSync(f);
console.log('wrote', out);
