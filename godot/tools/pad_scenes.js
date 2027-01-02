// The pad scenes pad_ref.mjs renders with 1.0's code; tools/pad_shots.gd sets up the same ones for PadArt. Keep the two in step.
const T0 = { a:-.13, x:56 + Math.cos(-.13) * 5, y:40 + Math.sin(-.13) * 5 * .85, knot:null };
MG.padSplit = { t:.6, T:T0, birch:false }; drawAxePad(0); snap('split_60');
MG.padSplit = null; MG.padHold = 0;
MG.stir = { cx:15, cy:10, w:1.0, spin:2, byKey:true }; drawStirPad(0); snap('stir');
MG.stir = null; drawStirPad(0); snap('stir_idle');
MG.season = { t:1, kind:'salt', c:.6, sd:1, fall:null }; drawSeasonPad(0); snap('season');
MG.season = { t:1, kind:'herbs', c:.55, sd:1, fall:{ t:.2, v:.4, grade:'good' } }; drawSeasonPad(0); snap('season_fall');
MG.pour = { fill:.5, tilt:.5, byKey:false, stop:false, c:.7, brim:false, g:[.6, .8], p:[.67, .73] }; drawPourPad(0); snap('pour');
MG.drop = { t:1, hx:40, left:2, fall:[{ x:50, y:30, gold:false }], inMug:[{ off:2, gold:false }], gold:true, sd:1, wob:false }; drawDropPad(0); snap('drop');
MG.dough = { phase:'pick', kinds:['choc', 'sugar', 'snick', 'ginger'], sel:1, t:0, placed:[], sd:1 }; drawDoughPad(0); snap('dough_pick');
MG.dough = { phase:'scoop', kinds:['choc'], sel:0, t:.5, placed:[{ x:31, y:34, grade:'perfect' }, { x:66, y:34, grade:'miss' }], sd:1 }; drawDoughPad(0); snap('dough');
MG.dough = null; N.oven = 'ready'; N.ovenB = .5; N.ovenType = 'ginger'; N.ovenMade = 6; drawOvenPad(0); snap('oven_ginger');
N.ovenB = 1.1; N.ovenType = 'snick'; drawOvenPad(0); snap('oven_burnt');
N.ovenB = .45; N.ovenType = 'sugar'; N.ovenMade = 5; drawOvenPad(0); snap('oven_sugar');
