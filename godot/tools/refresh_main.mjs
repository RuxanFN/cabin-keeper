// Brings the main folder up to date so new worktrees copy a current import cache (.worktreeinclude): pulls main, copies the
// models, imports, bakes the colliders. Does nothing if that was already done for the newest commit.
// Run from any worktree: node godot/tools/refresh_main.mjs [--dry]. Close the game first. GODOT=<path> picks another Godot.
// A big pull can import for over an hour: run it in the background. If it is cut off, run it again: it goes on where it stopped.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const MIN = 60_000;
const godot = process.env.GODOT || (process.platform === 'win32' ? 'godot_console' : 'godot');
const dry = process.argv.includes('--dry');

function run(what, cmd, args, { cwd, timeout = 5 * MIN } = {}) {
  const t0 = Date.now();
  const r = spawnSync(cmd, args, { cwd, timeout, encoding: 'utf8', maxBuffer: 1 << 28 });
  const out = (r.stdout || '') + (r.stderr || '');
  if (r.error || r.status !== 0) fail(what, r.error ? r.error.message : 'exit ' + r.status, out);
  return { out: out.trim(), secs: Math.round((Date.now() - t0) / 1000) };
}

// the reason comes last, so it still shows when the output is piped through tail
function fail(what, why, out = '') {
  console.error(`${out.slice(-2000)}\n${what} FAILED: ${why}`);
  if (locked) console.error(`REFRESH NOT FINISHED: ${OLD}\nRun it again: it goes on where it stopped.`);
  process.exit(1);
}

const OLD = 'the import cache in the main folder is out of date. A worktree made now (or just before this) copies it and imports for a long time.';
let locked = false;

const main = run('finding the main folder', 'git', ['worktree', 'list', '--porcelain']).out.split(/\r?\n/)[0].replace(/^worktree /, '');
const git = (...a) => run('git ' + a[0], 'git', a, { cwd: main }).out;
const branch = git('branch', '--show-current');
if (branch !== 'main') {
  console.error(`${main} is on "${branch}", not main: nothing done`);
  process.exit(1);
}
git('fetch', '-q', 'origin', 'main');
const want = git('rev-parse', 'origin/main');
const stamp = path.join(main, 'godot', '.godot', 'refreshed');   // the commit the last full run finished on
const done = fs.existsSync(stamp) ? fs.readFileSync(stamp, 'utf8') : '';
const busy = path.join(main, 'godot', '.godot', 'refreshing');   // there from start to finish, left behind by a run that was cut off: the process ids
const baked = path.join(main, 'godot', 'data', 'colliders.res');
const cutOff = refusedOrCutOff();
if (!cutOff && done === want && git('rev-parse', 'HEAD') === want && fs.existsSync(baked)) {
  console.log(`${main} is up to date (${want.slice(0, 8)})`);
  process.exit(0);
}
console.log(`${main}: ${git('rev-list', '--count', 'HEAD..origin/main')} new commits, last refreshed at ${done.slice(0, 8) || 'never'}`);
console.log(`NOT UP TO DATE${cutOff ? ' (the last refresh was cut off)' : ''}: ${OLD}`);
if (dry) process.exit(0);

if (refusedOrCutOff()) fs.rmSync(busy);
fs.mkdirSync(path.dirname(busy), { recursive: true });
try {
  fs.writeFileSync(busy, `${process.pid}\n`, { flag: 'wx' });
} catch (e) {
  fail('refresh', e.code === 'EEXIST' ? 'another one started at the same moment' : e.message);
}
locked = true;

git('merge', '--ff-only', '-q', 'origin/main');   // stops, changing nothing, rather than overwrite local edits
const project = path.join(main, 'godot');
run('copying the models', process.execPath, [path.join(project, 'tools', 'sync_assets.mjs')]);
keepFinished();
const imp = await runGodot('import', ['--import'], 240 * MIN);
const missing = imports().filter(f => f.dest.some(d => !fs.existsSync(path.join(project, d))));
if (missing.length) fail('import', `${missing.length} files not imported: ${missing.slice(0, 5).map(f => f.src).join(', ')}`, imp.out);
console.log(`imported in ${imp.secs} s`);
const bake = await runGodot('collider bake', ['--', '--inn', '--bake-colliders'], 10 * MIN);
if (!bake.out.includes('colliders baked: OK')) fail('collider bake', 'it did not say OK', bake.out);
console.log(`colliders baked in ${bake.secs} s`);
fs.writeFileSync(stamp, want);
fs.rmSync(busy);
console.log(`${main} is up to date (${want.slice(0, 8)})`);

// Stops here if another refresh is running; true if the last one was cut off.
// shortcut: another program can get a dead run's process id; then delete the file by hand, as the message says
function refusedOrCutOff() {
  if (!fs.existsSync(busy)) return false;
  const pids = fs.readFileSync(busy, 'utf8').split(/\s+/).filter(Boolean);
  const alive = pid => { try { process.kill(+pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } };
  if (!pids.some(alive)) return true;
  console.error(`ANOTHER REFRESH IS RUNNING (process ${pids.join(', ')}): nothing done. Until it finishes, ${OLD}\nIf no refresh is running, delete ${busy}`);
  process.exit(1);
}

// Godot's process id goes in the file too: Godot can outlive this script when only the script is killed.
function runGodot(what, args, timeout) {
  return new Promise(resolve => {
    const t0 = Date.now();
    let out = '';
    const p = spawn(godot, ['--headless', '--audio-driver', 'Dummy', '--path', project, ...args], { stdio: ['ignore', 'pipe', 'pipe'] });
    if (p.pid) fs.appendFileSync(busy, `${p.pid}\n`);
    const limit = setTimeout(() => p.kill(), timeout);
    for (const s of [p.stdout, p.stderr]) s.setEncoding('utf8').on('data', d => { out += d; });
    p.on('error', e => fail(what, e.message));
    p.on('close', code => {
      clearTimeout(limit);
      if (Date.now() - t0 >= timeout) fail(what, `cut off after ${timeout / MIN} minutes`, out);
      if (code !== 0) fail(what, `exit ${code}`, out);
      resolve({ out, secs: Math.round((Date.now() - t0) / 1000) });
    });
  });
}

// Every asset with an .import file: its source, what the import makes, and the name of its files in .godot/imported.
function imports() {
  return fs.readdirSync(project, { recursive: true })
    .filter(f => f.endsWith('.import') && !f.startsWith('.godot') && fs.existsSync(path.join(project, f.slice(0, -7))))
    .map(f => {
      const src = f.slice(0, -7).replaceAll('\\', '/');
      const dest = fs.readFileSync(path.join(project, f), 'utf8').match(/^dest_files=\[(.*)\]/m)?.[1] ?? '';
      return { src, dest: [...dest.matchAll(/res:\/\/([^"]+)/g)].map(m => m[1]), base: `.godot/imported/${path.basename(src)}-${md5('res://' + src)}` };
    });
}

function md5(data) {
  return createHash('md5').update(data).digest('hex');
}

// Godot notes what it has imported only when a whole import ends, so after a cut-off one it does the finished files again.
// Give its notes the new hash of each finished .import file; Godot still compares the source and the result itself.
// A changed model also queues its textures again, changed or not, by way of its old scene: without that scene it does not.
function keepFinished() {
  const notes = path.join(project, '.godot', 'editor', 'filesystem_cache10');
  if (!fs.existsSync(notes)) return;
  const hash = new Map();
  for (const { src, base } of imports()) {
    const file = path.join(project, base);
    if (!fs.existsSync(file + '.md5')) continue;
    const settings = path.join(project, src + '.import');
    if (fs.statSync(file + '.md5').mtimeMs >= fs.statSync(settings).mtimeMs) hash.set(src, md5(fs.readFileSync(settings)));
    if (fs.existsSync(file + '.scn') && !fs.readFileSync(file + '.md5', 'utf8').includes(`source_md5="${md5(fs.readFileSync(path.join(project, src)))}"`)) fs.rmSync(file + '.scn');
  }
  let dir = '';
  fs.writeFileSync(notes, fs.readFileSync(notes, 'utf8').split('\n').map(line => {
    const part = line.split('::');
    if (line.startsWith('::')) dir = part[1].slice('res://'.length).replace(/\/?$/, '/').replace(/^\/$/, '');
    const now = hash.get(dir + part[0]);
    if (!now || part.length < 9) return line;
    part[7] = part[7].split('<>').with(5, now).join('<>');
    return part.join('::');
  }).join('\n'));
}
