// Assembles dist/Spreadsheet Tycoon-win32-x64/ by hand from the Electron runtime:
// copies the runtime, packs the game into resources/app.asar, renames the exe and stamps icon + version info.
// (Used instead of @electron/packager, whose zip extraction exits silently on this Node version.)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import * as ResEdit from 'resedit';

const require = createRequire(import.meta.url);
const asar = require('@electron/asar');
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const NAME = pkg.productName, VERSION = pkg.version;

const runtime = path.join(root, 'node_modules', 'electron', 'dist');
if (!fs.existsSync(path.join(runtime, 'electron.exe'))) throw new Error('Electron runtime missing at ' + runtime);

const out = path.join(root, 'dist', `${NAME}-win32-x64`);
fs.rmSync(out, { recursive: true, force: true });
fs.cpSync(runtime, out, { recursive: true });
fs.rmSync(path.join(out, 'resources', 'default_app.asar'), { force: true });

// Stage the app: a minimal package.json plus the app/ folder.
const stage = path.join(root, 'dist', '.stage');
fs.rmSync(stage, { recursive: true, force: true });
fs.mkdirSync(stage, { recursive: true });
fs.writeFileSync(path.join(stage, 'package.json'), JSON.stringify({ name: pkg.name, productName: NAME, version: VERSION, main: 'app/main.js' }, null, 2));
fs.cpSync(path.join(root, 'app'), path.join(stage, 'app'), { recursive: true });
await asar.createPackage(stage, path.join(out, 'resources', 'app.asar'));
fs.rmSync(stage, { recursive: true, force: true });

// Rename the exe and stamp icon + version info.
const exePath = path.join(out, `${NAME}.exe`);
fs.renameSync(path.join(out, 'electron.exe'), exePath);
const exe = ResEdit.NtExecutable.from(fs.readFileSync(exePath), { ignoreCert: true });
const res = ResEdit.NtExecutableResource.from(exe);
const ico = ResEdit.Data.IconFile.from(fs.readFileSync(path.join(root, 'build', 'icon.ico')));
const group = res.entries.find(e => e.type === 14);
ResEdit.Resource.IconGroupEntry.replaceIconsForResource(res.entries, group ? group.id : 1, group ? group.lang : 1033, ico.icons.map(i => i.data));
const [vi] = ResEdit.Resource.VersionInfo.fromEntries(res.entries);
const [a, b, c] = VERSION.split('.').map(Number);
vi.setFileVersion(a, b, c, 0);
vi.setProductVersion(a, b, c, 0);
const langs = vi.getAllLanguagesForStringValues();
for (const lang of langs) {
  vi.setStringValues(lang, {
    ProductName: NAME, FileDescription: NAME, CompanyName: NAME, InternalName: NAME,
    OriginalFilename: `${NAME}.exe`, LegalCopyright: NAME, FileVersion: VERSION, ProductVersion: VERSION,
  });
}
vi.outputToResourceEntries(res.entries);
res.outputResource(exe);
fs.writeFileSync(exePath, Buffer.from(exe.generate()));

const size = fs.readdirSync(out, { recursive: true }).reduce((s, f) => { const p = path.join(out, f); const st = fs.statSync(p); return s + (st.isFile() ? st.size : 0); }, 0);
console.log(`Built ${path.relative(root, exePath)} (folder ${(size / 1048576).toFixed(0)} MB)`);

// Copy the zipped game into a shared Google Drive folder, if this machine opted in (see drive-drop.mjs).
const { driveDrop } = await import('./drive-drop.mjs');
driveDrop();
