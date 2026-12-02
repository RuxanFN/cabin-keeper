// Builds the macOS app: dist/Cabin Keeper-darwin-<arch>/Cabin Keeper.app, plus a zip of it to share.
// Run on a Mac, after tools/build-app.js:   node tools/package-mac.mjs [--arch=arm64|x64]
// (default: this Mac's own arch; arm64 for Apple silicon, x64 for older Intel Macs)
// It downloads the matching Electron for macOS (cached after the first time), puts the game in as app.asar,
// names the app, sets the icon, and signs it ad hoc so it opens on Apple silicon. It is not notarised, so the
// first time on another Mac: right-click the app, Open, then Open again.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

if (process.platform !== 'darwin') throw new Error('package-mac.mjs needs a Mac (it uses ditto, sips, iconutil and codesign).');

const require = createRequire(import.meta.url);
const asar = require('@electron/asar');
const { downloadArtifact } = require('@electron/get');
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const NAME = pkg.productName, VERSION = pkg.version;
const ELECTRON = require(path.join(root, 'node_modules', 'electron', 'package.json')).version;
const arch = (process.argv.find(a => a.startsWith('--arch=')) || '').slice(7) || process.arch;
if (!['arm64', 'x64'].includes(arch)) throw new Error('arch must be arm64 or x64, not ' + arch);
const run = (cmd, args) => execFileSync(cmd, args, { stdio: 'inherit' });
if (!fs.existsSync(path.join(root, 'app', 'index.html'))) throw new Error('Run node tools/build-app.js first.');

// 1. Electron for macOS, unpacked with ditto (it keeps the frameworks' symlinks and permissions)
const zip = await downloadArtifact({ version: ELECTRON, artifactName: 'electron', platform: 'darwin', arch });
const out = path.join(root, 'dist', `${NAME}-darwin-${arch}`);
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
run('ditto', ['-x', '-k', zip, out]);
const appDir = path.join(out, `${NAME}.app`);
fs.renameSync(path.join(out, 'Electron.app'), appDir);
for (const f of fs.readdirSync(out)) if (f !== `${NAME}.app`) fs.rmSync(path.join(out, f), { recursive: true, force: true });   // licences, version file
const res = path.join(appDir, 'Contents', 'Resources');
fs.rmSync(path.join(res, 'default_app.asar'), { force: true });

// 2. The game, packed the same way as the Windows build
const stage = path.join(root, 'dist', '.stage-mac');
fs.rmSync(stage, { recursive: true, force: true });
fs.mkdirSync(stage, { recursive: true });
fs.writeFileSync(path.join(stage, 'package.json'), JSON.stringify({ name: pkg.name, productName: NAME, version: VERSION, main: 'app/main.js' }, null, 2));
fs.cpSync(path.join(root, 'app'), path.join(stage, 'app'), { recursive: true });
await asar.createPackage(stage, path.join(res, 'app.asar'));
fs.rmSync(stage, { recursive: true, force: true });

// 3. Icon: an .icns made from app/icon.png
const iconset = path.join(root, 'dist', 'icon.iconset');
fs.rmSync(iconset, { recursive: true, force: true });
fs.mkdirSync(iconset);
for (const s of [16, 32, 128, 256]){
  run('sips', ['-z', String(s), String(s), path.join(root, 'app', 'icon.png'), '--out', path.join(iconset, `icon_${s}x${s}.png`)]);
  if (s <= 128) run('sips', ['-z', String(s * 2), String(s * 2), path.join(root, 'app', 'icon.png'), '--out', path.join(iconset, `icon_${s}x${s}@2x.png`)]);
}
run('iconutil', ['-c', 'icns', iconset, '-o', path.join(res, 'electron.icns')]);
fs.rmSync(iconset, { recursive: true, force: true });

// 4. Name and version in Info.plist (the executable keeps its name, so Electron still finds its helper apps)
const plist = path.join(appDir, 'Contents', 'Info.plist');
const set = (key, val) => run('plutil', ['-replace', key, '-string', val, plist]);
set('CFBundleName', NAME); set('CFBundleDisplayName', NAME);
set('CFBundleIdentifier', 'com.cabinkeeper.game');
set('CFBundleShortVersionString', VERSION); set('CFBundleVersion', VERSION);
set('LSApplicationCategoryType', 'public.app-category.games');

// 5. Ad-hoc signature (the edits above break Electron's own one, and Apple silicon won't run unsigned code)
run('xattr', ['-cr', appDir]);
run('codesign', ['--force', '--deep', '--sign', '-', appDir]);

// 6. A zip to share (ditto keeps what Finder's own zip would)
const zipOut = path.join(root, 'dist', `${NAME}-darwin-${arch}.zip`);
fs.rmSync(zipOut, { force: true });
run('ditto', ['-c', '-k', '--sequesterRsrc', '--keepParent', appDir, zipOut]);
console.log(`Built ${path.relative(root, appDir)} and ${path.relative(root, zipOut)} (${(fs.statSync(zipOut).size / 1048576).toFixed(0)} MB)`);
