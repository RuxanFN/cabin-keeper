// Copies the web game into the desktop app and swaps every online dependency for a bundled file
// (three.js, its post-processing add-ons, and the fonts), so the .exe runs fully offline.
// Run with: node tools/build-app.js
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const app = path.join(root, 'app');
const src = path.join(root, '..', 'cabin-keeper.html');
const nm = path.join(root, 'node_modules');

// three.js + the add-ons the game imports
const vendor = path.join(app, 'vendor');
fs.rmSync(vendor, { recursive: true, force: true });
fs.mkdirSync(path.join(vendor, 'addons'), { recursive: true });
fs.copyFileSync(path.join(nm, 'three', 'build', 'three.module.js'), path.join(vendor, 'three.module.js'));
for (const dir of ['postprocessing', 'shaders', 'utils', 'loaders']){
  fs.cpSync(path.join(nm, 'three', 'examples', 'jsm', dir), path.join(vendor, 'addons', dir), { recursive: true });
}

// the pixel-art opening is its own module
fs.copyFileSync(path.join(root, '..', 'intro.js'), path.join(app, 'intro.js'));
// so is the title screen's music
fs.copyFileSync(path.join(root, '..', 'menu-music.js'), path.join(app, 'menu-music.js'));
// and the studio splash
fs.copyFileSync(path.join(root, '..', 'kc-splash.js'), path.join(app, 'kc-splash.js'));
// and the logo on the title screen
fs.copyFileSync(path.join(root, '..', 'cabin-logo.svg'), path.join(app, 'cabin-logo.svg'));

// Blender models
const assetsOut = path.join(app, 'assets');
fs.rmSync(assetsOut, { recursive: true, force: true }); fs.mkdirSync(assetsOut, { recursive: true });
for (const f of fs.readdirSync(path.join(root, '..', 'assets')).filter(f => f.endsWith('.json'))) fs.copyFileSync(path.join(root, '..', 'assets', f), path.join(assetsOut, f));
// soundtrack + fireplace loop
for (const dir of ['music', 'sfx']){   // recorded voice lines were retired in favour of a typewriter tick
  const from = path.join(root, '..', 'assets', dir);
  if (fs.existsSync(from)) fs.cpSync(from, path.join(assetsOut, dir), { recursive: true });
}

// fonts
const fontDir = path.join(app, 'fonts');
fs.mkdirSync(fontDir, { recursive: true });
const fonts = [
  ['Silkscreen', 'silkscreen', 400],
  ['Nunito', 'nunito', 500], ['Nunito', 'nunito', 600], ['Nunito', 'nunito', 700], ['Nunito', 'nunito', 800],
  ['Nunito', 'nunito', 700, 'italic'], ['Nunito', 'nunito', 800, 'italic'],   // real italics for the HUD tips and guest reviews
];
const faces = fonts.map(([family, pkg, weight, style = 'normal']) => {
  const file = `${pkg}-latin-${weight}-${style}.woff2`;
  fs.copyFileSync(path.join(nm, '@fontsource', pkg, 'files', file), path.join(fontDir, file));
  return `@font-face{font-family:"${family}";font-style:${style};font-weight:${weight};font-display:swap;src:url("fonts/${file}") format("woff2")}`;
}).join('\n');

let html = fs.readFileSync(src, 'utf8');
html = html.replace(/<link rel="preconnect"[^>]*>\n?/g, '');
html = html.replace(/<link rel="stylesheet" href="https:\/\/fonts\.googleapis\.com[^>]*>\n?/, '');
html = html.replace('<style>', '<style>\n' + faces + '\n');
html = html.replace('https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js', './vendor/three.module.js');
html = html.replace('https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/', './vendor/addons/');
// Test helpers are for development only.
html = html.replace(/\nwindow\.__CK = [^\n]*\n/, '\n');
html = '<!doctype html>\n<html lang="en">\n<head>\n' + html.replace('<canvas id="c"', '</head>\n<body>\n<canvas id="c"') + '\n</body>\n</html>\n';

for (const bad of ['googleapis', 'jsdelivr', '__CK']) if (html.includes(bad)) throw new Error(bad + ' still present in the desktop build');
fs.writeFileSync(path.join(app, 'index.html'), html);
console.log(`Wrote app/index.html (${(html.length / 1024).toFixed(1)} KB), three.js, ${fonts.length} fonts`);
