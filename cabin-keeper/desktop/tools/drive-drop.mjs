// After a build, zips dist/Cabin Keeper-win32-x64 and copies it into a Google Drive for Desktop folder,
// so whoever that Drive folder is shared with always has the newest game.
// Opt-in per machine: create tools/drive-drop.local.json (gitignored), e.g.
//   { "folder": "G:\\My Drive\\Cabin Keeper" }
// Without that file this does nothing. Runs on its own too: node tools/drive-drop.mjs
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const cfgPath = path.join(root, 'tools', 'drive-drop.local.json');

export function driveDrop() {
  if (!fs.existsSync(cfgPath)) return;
  const { folder } = JSON.parse(fs.readFileSync(cfgPath, 'utf8'));
  if (!folder || !fs.existsSync(folder)) {
    console.warn(`Drive drop skipped: folder not found (${folder}). Is Google Drive for Desktop running?`);
    return;
  }
  const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
  const dirName = `${pkg.productName}-win32-x64`;
  const dist = path.join(root, 'dist');
  const zipName = `${dirName}.zip`;
  const zipPath = path.join(dist, zipName);
  fs.rmSync(zipPath, { force: true });
  // Windows' built-in tar writes zips and, unlike Compress-Archive, works while the exe is open.
  // Call it by full path: from Git Bash, plain `tar` is GNU tar, which ignores -a and writes a tar file named .zip.
  const winTar = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'tar.exe');
  execFileSync(winTar, ['-a', '-c', '-f', zipName, dirName], { cwd: dist, stdio: 'inherit' });
  if (fs.readFileSync(zipPath).subarray(0, 2).toString() !== 'PK') throw new Error(`${zipName} is not a real zip`);

  // Same file name every time, so Drive keeps one file (with version history) and the shared link never changes.
  fs.copyFileSync(zipPath, path.join(folder, zipName));

  let commit = 'unknown';
  try { commit = execFileSync('git', ['log', '-1', '--format=%h %s'], { cwd: root, encoding: 'utf8' }).trim(); } catch {}
  const stamp = new Date().toLocaleString();
  fs.writeFileSync(path.join(folder, 'Latest build.txt'),
    `Cabin Keeper ${pkg.version}\nBuilt: ${stamp}\nCommit: ${commit}\n\nUnzip, then run "Cabin Keeper.exe".\n`);
  const mb = (fs.statSync(zipPath).size / 1048576).toFixed(0);
  console.log(`Copied ${zipName} (${mb} MB) to ${folder}; Google Drive will upload it.`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) driveDrop();
