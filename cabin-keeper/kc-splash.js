/* KC Studios splash screen, shown on every launch before the title. A left click skips to the fade-out.
   The pixel cabin roof builds over the letters KC, the chimney starts to smoke, the studio name types in,
   then everything fades out. About 5.5 seconds. Light pixel snow falls the whole time.

   kcSplash({ onLogo, onOut, onDone, onInput })
     onLogo:  the roof starts to build (the game starts the fire crackle here)
     onOut:   the fade-out begins (the game raises the title under it)
     onDone:  the splash is gone
     onInput: a key or click during the splash; the game never sees it, so this is where audio can be unlocked
   Needs the Silkscreen font on the page. With "reduce motion" on, it shows the finished logo with no animation. */
const ROOF = ['......#......', '.....###.....', '....#####....', '...#######...', '..#########..', '.###########.', '#############'];
const K = ['#...#', '#..#.', '#.#..', '##...', '#.#..', '#..#.', '#...#'];
const C = ['.####', '#....', '#....', '#....', '#....', '#....', '.####'];
const COL = { roof:'#D9824B', roofTop:'#E9A15F', letters:'#FFF6E8', chimney:'#7C6B64', word:'#FFE7C4', night:'#0B1020' };
// timeline in seconds from the start
const T = { roof:.5, chimney:1.15, letters:1.4, smoke:1.7, glow:1.0, word:2.3, out:4.8, fade:.8 };
const NAME = 'KC STUDIOS';
const GRID_W = 13, GRID_H = 19, TOP = 4;   // mark grid: rows -4..14, smoke lives in the top 4 rows

const CSS = `
.kc-splash{position:fixed; inset:0; z-index:9999; background:${COL.night}; display:flex; flex-direction:column; align-items:center; justify-content:center;
  cursor:none; user-select:none; -webkit-user-select:none}
.kc-splash.out{animation:kcOut var(--fade) ease-in forwards}
.kc-splash canvas{position:absolute; inset:0; width:100%; height:100%}
.kc-glow{position:absolute; left:50%; top:46%; width:var(--gw); height:var(--gw); transform:translate(-50%,-50%); border-radius:50%;
  background:radial-gradient(closest-side, rgba(217,130,75,.30), rgba(217,130,75,.10) 55%, rgba(217,130,75,0));
  opacity:0; animation:kcGlowIn 1.4s ease-out ${T.glow}s forwards, kcFlicker 2.6s ease-in-out ${T.glow + 1.4}s infinite}
.kc-mark{position:relative; display:block; filter:drop-shadow(0 0 var(--gr) rgba(255,170,90,.42))}
.kc-mark .p{animation:kcDrop .27s steps(3,end) var(--d) both}
.kc-mark .l{animation:kcPop .2s steps(2,end) var(--d) both}
.kc-mark .s{opacity:0; animation:kcSmoke 2.4s steps(8,end) var(--d) infinite}
.kc-word{position:relative; margin-top:var(--gap); font:400 var(--fs)/1 "Silkscreen", monospace; letter-spacing:.24em; margin-right:-.24em;
  color:${COL.word}; white-space:pre; text-shadow:0 .05em 0 #2E1E1A, 0 0 .04em #2E1E1A, 0 0 .42em rgba(255,170,90,.4)}
.kc-word span{display:inline-block; animation:kcType .18s steps(2,end) var(--d) both}
.kc-splash.calm *{animation:none !important}
.kc-splash.calm .kc-glow{opacity:1}
@keyframes kcOut{from{opacity:1} to{opacity:0}}
@keyframes kcDrop{from{opacity:0; transform:translateY(-2px)} to{opacity:1; transform:none}}
@keyframes kcPop{from{opacity:0} to{opacity:1}}
@keyframes kcType{from{opacity:0; transform:translateY(.25em)} to{opacity:1; transform:none}}
@keyframes kcGlowIn{to{opacity:1}}
@keyframes kcFlicker{0%,100%{opacity:1} 40%{opacity:.82} 55%{opacity:.95} 70%{opacity:.86}}
@keyframes kcSmoke{0%{opacity:0; transform:translate(0,0)} 12%{opacity:.6} 60%{opacity:.35} 100%{opacity:0; transform:translate(1px,-4px)}}`;

function markSVG(){
  const rects = [];
  const rect = (c, r, fill, cls, d) => rects.push(`<rect class="${cls}" x="${c}" y="${r + TOP}" width="1" height="1" fill="${fill}" style="--d:${d.toFixed(3)}s"/>`);
  // smoke puffs leave the chimney top one after another, forever
  for (let i = 0; i < 3; i++) rect(9 + (i % 2), 1, COL.letters, 's', T.smoke + i * .8);
  // the chimney rises out of the roof slope (drawn first so the roof covers its foot)
  for (let r = 4; r >= 2; r--){ rect(9, r, COL.chimney, 'p', T.chimney + (4 - r) * .07); rect(10, r, COL.chimney, 'p', T.chimney + (4 - r) * .07); }
  // the roof builds from the eave up to the peak, each row from the middle outwards
  ROOF.forEach((row, r) => [...row].forEach((ch, c) => { if (ch === '#') rect(c, r, r < 2 ? COL.roofTop : COL.roof, 'p', T.roof + (6 - r) * .09 + Math.abs(c - 6) * .012); }));
  // the letters sweep in column by column
  const letter = (rows, x0) => rows.forEach((row, r) => [...row].forEach((ch, c) => { if (ch === '#') rect(x0 + c, 8 + r, COL.letters, 'l', T.letters + (x0 + c) * .035 + r * .012); }));
  letter(K, 1); letter(C, 7);
  return `<svg class="kc-mark" viewBox="0 0 ${GRID_W} ${GRID_H}" shape-rendering="crispEdges" aria-hidden="true">${rects.join('')}</svg>`;
}

// slow pixel snow behind the mark
function snow(canvas, px){
  const ctx = canvas.getContext('2d'), dpr = devicePixelRatio || 1;
  canvas.width = innerWidth * dpr; canvas.height = innerHeight * dpr;
  const size = Math.max(2, Math.round(px * .28)) * dpr;
  const flakes = Array.from({ length:90 }, () => ({ x:Math.random(), y:Math.random(), v:.018 + Math.random() * .03, s:Math.random() * 6.28, a:.15 + Math.random() * .35 }));
  let last = performance.now(), raf = 0;
  const tick = now => {
    const dt = Math.min(.05, (now - last) / 1000); last = now;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    for (const f of flakes){
      f.y += f.v * dt; f.s += dt * .7;
      if (f.y > 1.02){ f.y = -.02; f.x = Math.random(); }
      const x = Math.round((f.x + Math.sin(f.s) * .006) * canvas.width / size) * size, y = Math.round(f.y * canvas.height / size) * size;
      ctx.fillStyle = `rgba(255,246,232,${f.a})`; ctx.fillRect(x, y, size, size);
    }
    raf = requestAnimationFrame(tick);
  };
  raf = requestAnimationFrame(tick);
  return () => cancelAnimationFrame(raf);
}

export function kcSplash({ onLogo, onOut, onDone, onInput }){
  const st = document.createElement('style'); st.textContent = CSS; document.head.appendChild(st);
  // whole screen pixels: one mark pixel is an integer number of screen pixels, so the art stays crisp
  const px = Math.max(4, Math.round(Math.min(innerWidth, innerHeight) * .024));
  const el = document.createElement('div');
  el.className = 'kc-splash';
  el.setAttribute('role', 'img'); el.setAttribute('aria-label', 'KC Studios');
  el.style.cssText = `--fade:${T.fade}s; --gw:${px * 34}px; --gr:${px * .9}px; --gap:${px * 1.6}px; --fs:${px * 1.9}px`;
  el.innerHTML = `<canvas></canvas><div class="kc-glow"></div>${markSVG()}<div class="kc-word">${[...NAME].map((ch, i) => `<span style="--d:${(T.word + i * .06).toFixed(2)}s">${ch === ' ' ? '&nbsp;' : ch}</span>`).join('')}</div>`;
  const svg = el.querySelector('svg'); svg.style.width = GRID_W * px + 'px'; svg.style.height = GRID_H * px + 'px';
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (calm) el.classList.add('calm');
  document.body.appendChild(el);
  const stopSnow = calm ? () => {} : snow(el.querySelector('canvas'), px);

  // every key and click during the splash stops here, so nothing leaks into the title behind it; a left click skips to the fade
  let going = false;
  const out = () => {
    if (going) return; going = true; clearTimeout(logoT); clearTimeout(outT);
    el.classList.add('out'); onOut();
    setTimeout(() => {
      kinds.forEach(k => removeEventListener(k, swallow, { capture:true }));
      stopSnow(); el.remove(); st.remove(); onDone();
    }, T.fade * 1000);
  };
  const swallow = e => { e.preventDefault(); e.stopImmediatePropagation(); onInput(); if (e.type === 'pointerdown' && e.button === 0) out(); };
  const kinds = ['keydown', 'keyup', 'pointerdown', 'pointerup', 'mousedown', 'mouseup', 'click', 'wheel', 'contextmenu'];
  kinds.forEach(k => addEventListener(k, swallow, { capture:true, passive:false }));

  const logoT = setTimeout(onLogo, T.roof * 1000);
  const outT = setTimeout(out, T.out * 1000);
}
