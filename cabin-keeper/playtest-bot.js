// Dev-only playtest bot (not shipped: build-app.js only copies cabin-keeper.html).
// Plays a night like an attentive player: walks between jobs at player speed, aims at things and presses E,
// serves through the real guest interactions. Chopping, pouring and carrying the cat are approximated with
// fixed time costs (the same in both builds), since their mini-games run on animation frames.
window.runBotNight = async function(night, ups = {}, opts = {}){
  const C = __CK, T = C.THREE, G = C.G;
  G.tutDone = true; G.wishTutDone = true; G.stock = 10; G.up = Object.assign({}, ups); G.night = night; G.plan = { night, event:opts.event || null, challenge:null };
  if (opts.gifts) opts.gifts.forEach(k => { G.gifts[k] = true; });
  C.startNight(); C.applyUpgrades && C.applyUpgrades(); C.N.open = true;   // the bot opens up straight away
  const N = C.N, S = { idle:0, walk:0, work:0, clicks:0, failed:0, wishes:0, log:[] };
  const posOf = id => { let o = null; C.scene.traverse(m => { if (!o && m.isMesh && m.userData.id === id && (m.visible !== false)) o = m; }); if (!o) return null; return new T.Box3().setFromObject(o).getCenter(new T.Vector3()); };
  let me = new T.Vector3(.6, 0, 1.3);
  const step = sec => { const n = Math.max(1, Math.round(sec / .25)); for (let i = 0; i < n; i++){ C.advance(.25); if (C.dlg){ S.clicks += C.skipDialog(); } } };
  const walkTo = (x, z) => { const d = Math.hypot(x - me.x, z - me.z), t = d / 2.2; S.walk += t; step(t); me.set(x, 0, z); C.player.pos.set(x, 0, z); };
  // aim at real surface points (several static props are merged into one mesh, so a bounding-box centre can be empty air)
  const allPos = id => { const out = []; C.scene.traverse(m => { if (m.isMesh && m.userData.id === id && m.visible !== false){ const pa = m.geometry.attributes.position, st = Math.max(1, Math.floor(pa.count / 12)); for (let i = 0; i < pa.count; i += st) out.push(m.localToWorld(new T.Vector3().fromBufferAttribute(pa, i))); } }); return out.slice(0, 48); };
  const aimUse = (id, stand) => {
    const stands = [stand, [stand[0] + .4, stand[1] + .3], [stand[0] - .3, stand[1] + .5], [stand[0] + .2, stand[1] - .3]];
    walkTo(stand[0], stand[1]);
    for (const p of allPos(id)) for (const st of stands){
      const dx = p.x - st[0], dz = p.z - st[1]; C.look(st[0], st[1], Math.atan2(-dx, -dz), Math.atan2(p.y - 1.62, Math.hypot(dx, dz)));
      if (C.lookTarget() === id){ C.interactNow(); if (C.dlg) S.clicks += C.skipDialog(); step(.6); S.work += .6; return true; }
    }
    S.miss = (S.miss || 0) + 1; return false; };
  const here = () => C.guests.filter(g => g.state === 'sitting' || g.state === 'fed');
  const seatStand = g => { const p = g.p.position; return [p.x + (me.x > p.x ? .7 : -.7) * .6, p.z + .6]; };
  const serve = (g, sel) => { const p = g.p.position; walkTo(p.x + .5, p.z + .6); N.sel = sel; C.talkToGuest(C.guests.indexOf(g)); if (C.dlg) S.clicks += C.skipDialog(); step(.5); };
  const shelfStand = [-2.8, -1.9];
  const wanted = () => { const open = C.unlockedRecipes(); const h = here().filter(g => C.pending(g).includes('food')); return (h.map(g => g.data.likes).find(r => open.includes(r)) || open[0]); };
  const PARTS = { soup:['potato', 'carrot'], stew:['turnip', 'barley'], porridge:['oats', 'honey'], chowder:['corn', 'potato'] };
  let guard = 0;
  while (C.mode === 'play' && N.time < 355 && guard++ < 4000){
    const t0 = N.time;
    const knock = C.guests.findIndex(g => g.state === 'knocking');
    const hungry = here().filter(g => C.pending(g).includes('food') && g.state === 'sitting' && !g.hearth);
    const cold = here().find(g => C.pending(g).includes('cold') && !g.hearth);
    const cocoa = here().find(g => C.pending(g).includes('cocoa') && !g.cocoa && !g.hearth);
    const lonely = here().find(g => C.pending(g).includes('company'));
    const catW = here().find(g => C.pending(g).includes('cat'));
    if (knock >= 0){ walkTo(2, 2.3); C.talkToGuest(knock); step(2); continue; }
    const fresh = here().find(g => !g.talked && !g.hearth); if (fresh){ const p = fresh.p.position; walkTo(p.x + .5, p.z + .6); N.sel = null; C.talkToGuest(C.guests.indexOf(fresh)); if (C.dlg) S.clicks += C.skipDialog(); step(1); continue; }   // read what they want
    if (N.doorOpen && !C.guests.some(g => g.state === 'arriving')){ aimUse('door', [2, 2.2]); continue; }
    if (N.fire < 40 && N.wood > 0){ aimUse('fire', [0, -1.2]); continue; }
    if (N.wood < 2){ walkTo(-2.4, 5.4); step(14); S.work += 14; N.wood = Math.min(N.wood + 3, 9); continue; }   // chop (approximated)
    if (N.bowl && hungry.length){ serve(hungry[0], 'bowl'); continue; }
    if (hungry.length && (N.pot === 'ready' || (N.pot2 && N.pot2.state === 'ready'))){ aimUse(N.pot === 'ready' ? 'pot' : 'pot2', [.4, -1.6]); continue; }
    if (N.cup && cocoa){ serve(cocoa, 'cup'); continue; }
    if (N.blanket && cold){ serve(cold, 'blanket'); continue; }
    if (hungry.length && !N.veg && (N.pot === 'empty' || (C.U('pot2') && N.pot2 && N.pot2.state === 'empty')) && (N.pot !== 'cooking' || hungry.length > 1)){
      const r = wanted(); for (const k of PARTS[r] || PARTS.soup) aimUse('ing_' + k, shelfStand); continue; }
    if (N.veg){ aimUse(N.pot === 'empty' ? 'pot' : 'pot2', [.4, -1.6]); continue; }
    if (cold && !N.blanket){ aimUse('chest', [.38, 1.9]); continue; }
    if (cocoa && N.kettle === 'empty' && !N.cup){ aimUse('kettle', [-.9, -1.3]); continue; }
    if (cocoa && N.kettle === 'ready' && !N.cup){ walkTo(-.9, -1.3); step(3); S.work += 3; N.kettle = 'empty'; N.cup = true; N.cupQ = 'ok'; continue; }   // pour (approximated)
    if (lonely){ const p = lonely.p.position; walkTo(p.x + .6, p.z + .5); step(13); S.work += 13; continue; }
    if (catW){ walkTo(C.cat.position.x, C.cat.position.z); step(1.5); const p = catW.p.position; walkTo(p.x + .5, p.z + .5); C.needDone(catW, 'cat', true); step(1); continue; }   // carry the cat (approximated)
    if (C.canSleep() && N.time > 120 && !C.guests.some(g => g.state === 'none')){ break; }
    // free time: the new build has optional things to do (fishing, stargazing); the bot takes them when nothing is pending
    if (opts.optional && C.FISH && N.time < 300 && !hungry.length && !cold && !cocoa){
      if (!N.brazier && N.wood > 2){ walkTo(-2.25, -6.0); N.wood--; N.brazier = true; step(1); }
      walkTo(-1.05, -7.75); step(6 + Math.random() * 5); const t = 3 + Math.random() * 3; step(t); S.opt = (S.opt || 0) + 11;
      if (Math.random() < .75){ N.fishStock = (N.fishStock || 0) + 1; (N.fishTonight = N.fishTonight || []).push('trout'); S.fish = (S.fish || 0) + 1; }
      walkTo(0, 1); continue; }
    step(1); S.idle += 1;
  }
  const gs = C.guests.filter(g => g.state !== 'none');
  gs.forEach(g => { Object.values(g.needs || {}).forEach(v => { S.wishes++; if (v.failed) S.failed++; }); });
  C.guests.forEach(g => C.rateGuest(g));
  const stars = gs.map(g => g.stars), tips = C.guests.reduce((a, g) => a + (g.tip || 0), 0);
  return { night, guests:C.guests.length, stars:(stars.reduce((a, b) => a + b, 0) / (stars.length || 1)).toFixed(2), tips, endTime:Math.round(N.time),
    idlePct:Math.round(S.idle / Math.max(1, N.time) * 100), walkPct:Math.round(S.walk / Math.max(1, N.time) * 100), failed:S.failed + '/' + S.wishes, dialogPages:S.clicks, optionalPct:Math.round((S.opt || 0) / Math.max(1, N.time) * 100), fish:S.fish || 0, botMisses:S.miss || 0 };
};
