// Bakes the 1.0 pixel opening (cabin-keeper/intro.js paints it in code) to PNG stills in godot/assets/intro/.
// Run: node godot/tools/bake_intro.mjs, then open the printed URL in any browser. It saves 640x360 frames
// (2 px per art pixel; Godot scales them up with nearest filtering) and tells you when it is done.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const src = path.join(here, '..', '..', 'cabin-keeper');
const out = path.join(here, '..', 'assets', 'intro');
const PAGE = `<!doctype html><body style="background:#000;color:#ccc;font:14px monospace">
<canvas id="c" style="width:640px;height:360px;display:block"></canvas><pre id="log">baking...</pre>
<script type="module">
import { devRender } from './intro.js';
const SHOTS = { mountain:[0, 3, 6, 9, 11.9], cabin:[0, 3, 6, 9, 11.9], letter:[0, 8, 16, 23], hearth:[0, 5, 10, 15, 18.9] };
const cv = document.getElementById('c'), log = document.getElementById('log');
for (const [name, times] of Object.entries(SHOTS)) for (let i = 0; i < times.length; i++) {
  devRender(cv, name, times[i]);
  const blob = await new Promise(r => cv.toBlob(r, 'image/png'));
  await fetch('/save?name=' + name + '_' + i + '.png', { method:'POST', body:blob });
  log.textContent += ' ' + name + '_' + i;
}
log.textContent += ' DONE'; document.title = 'DONE';
</script>`;
http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  if (req.method === 'POST' && u.pathname === '/save') {
    const name = path.basename(u.searchParams.get('name'));
    const chunks = []; req.on('data', c => chunks.push(c)).on('end', () => { fs.writeFileSync(path.join(out, name), Buffer.concat(chunks)); res.end('ok'); });
  } else if (u.pathname === '/') { res.setHeader('content-type', 'text/html'); res.end(PAGE); }
  else { const f = path.join(src, path.basename(u.pathname)); if (fs.existsSync(f)) { res.setHeader('content-type', f.endsWith('.js') ? 'text/javascript' : 'application/octet-stream'); res.end(fs.readFileSync(f)); } else { res.statusCode = 404; res.end(); } }
}).listen(8765, () => console.log('open http://localhost:8765/'));
