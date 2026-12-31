// Brings the main folder up to date so new worktrees copy a current import cache (.worktreeinclude): pulls main, copies the
// models, imports, bakes the colliders. Does nothing if that was already done for the newest commit.
// Run from any worktree: node godot/tools/refresh_main.mjs [--dry]. Close the game first. GODOT=<path> picks another Godot.
// A big pull can import for over an hour: run it in the background. If it is cut off, run it again: it goes on where it stopped.
// Files another worktree on this PC has already imported are copied from there, so a texture is compressed once per PC.
// With --here it does the same for the worktree you are in, without pulling: copies the models, imports, bakes the colliders.
// Once the main folder is current, it also deletes the import cache (up to 8 GB each) of every worktree not used for two days.
// --here brings one back. --dry only lists them.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const MIN = 60_000;
const IDLE_DAYS = 2;
const godot = process.env.GODOT || (process.platform === 'win32' ? 'godot_console' : 'godot');
const dry = process.argv.includes('--dry');
const here = process.argv.includes('--here');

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
  if (locked) console.error(`${here ? 'IMPORT NOT FINISHED' : `REFRESH NOT FINISHED: ${OLD}`}\nRun it again: it goes on where it stopped.`);
  process.exit(1);
}

const OLD = 'the import cache in the main folder is out of date. A worktree made now (or just before this) copies it and imports for a long time.';
let locked = false;

const folders = run('finding the folders', 'git', ['worktree', 'list', '--porcelain']).out.split(/\r?\n/).filter(l => l.startsWith('worktree ')).map(l => l.slice(9));
const main = folders[0];
const root = here ? run('finding this folder', 'git', ['rev-parse', '--show-toplevel']).out : main;
if (here && root === main) fail('--here', 'this is the main folder: run it without --here');
const project = path.join(root, 'godot');
const git = (...a) => run('git ' + a[0], 'git', a, { cwd: main }).out;
const stamp = path.join(project, '.godot', 'refreshed');   // the commit the last full run finished on
// there from start to finish, left behind by a run that was cut off: the process ids. A new worktree may hold a copy of the main folder's
const busy = path.join(project, '.godot', here ? 'importing' : 'refreshing');
let want = '';
if (!here) {
  const branch = git('branch', '--show-current');
  if (branch !== 'main') {
    console.error(`${main} is on "${branch}", not main: nothing done`);
    process.exit(1);
  }
  git('fetch', '-q', 'origin', 'main');
  want = git('rev-parse', 'origin/main');
  const done = fs.existsSync(stamp) ? fs.readFileSync(stamp, 'utf8') : '';
  const cutOff = refusedOrCutOff();
  if (!cutOff && done === want && git('rev-parse', 'HEAD') === want && fs.existsSync(path.join(project, 'data', 'colliders.res'))) {
    console.log(`${main} is up to date (${want.slice(0, 8)})`);
    clearIdleCaches();
    process.exit(0);
  }
  console.log(`${main}: ${git('rev-list', '--count', 'HEAD..origin/main')} new commits, last refreshed at ${done.slice(0, 8) || 'never'}`);
  console.log(`NOT UP TO DATE${cutOff ? ' (the last refresh was cut off)' : ''}: ${OLD}`);
  // git would refuse the pull; found before the lock, so the next run does not take this one for cut off
  const lines = (...a) => git(...a).split(/\r?\n/).filter(Boolean);
  const incoming = new Set(lines('diff', '--name-only', 'HEAD...origin/main'));
  const blocking = [...lines('diff', '--name-only', 'HEAD'), ...lines('ls-files', '-o', '--exclude-standard')].filter(f => incoming.has(f));
  if (blocking.length) {
    console.error(`BLOCKED: ${main} has uncommitted changes to files that main changes too:\n  ${blocking.join('\n  ')}\nRunning it again will not help. Move them to a branch first (ask whose they are), then refresh.`);
    process.exit(1);
  }
}
if (dry) process.exit(0);

if (refusedOrCutOff()) fs.rmSync(busy);
fs.mkdirSync(path.dirname(busy), { recursive: true });
try {
  fs.writeFileSync(busy, `${process.pid}\n`, { flag: 'wx' });
} catch (e) {
  fail('refresh', e.code === 'EEXIST' ? 'another one started at the same moment' : e.message);
}
locked = true;

if (!here) git('merge', '--ff-only', '-q', 'origin/main');   // stops, changing nothing, rather than overwrite local edits
run('copying the models', process.execPath, [path.join(project, 'tools', 'sync_assets.mjs')]);
console.log(`${keepFinished()} files reused from other worktrees`);
const imp = await runGodot('import', ['--import'], 240 * MIN);
const missing = imports().filter(f => f.dest.some(d => !fs.existsSync(path.join(project, d))));
if (missing.length) fail('import', `${missing.length} files not imported: ${missing.slice(0, 5).map(f => f.src).join(', ')}`, imp.out);
console.log(`imported in ${imp.secs} s`);
const bake = await runGodot('collider bake', ['--', '--inn', '--bake-colliders'], 10 * MIN);
if (!bake.out.includes('colliders baked: OK')) fail('collider bake', 'it did not say OK', bake.out);
console.log(`colliders baked in ${bake.secs} s`);
if (!here) fs.writeFileSync(stamp, want);
fs.rmSync(busy);
console.log(`${root} is ${here ? 'imported' : `up to date (${want.slice(0, 8)})`}`);
if (!here) clearIdleCaches();

// Deletes only godot/.godot, which an import makes again. Never the main folder's, nor that of the worktree this runs from.
// shortcut: a game left running for two days in an untouched worktree loses its cache too; look for its process if that ever happens
function clearIdleCaches() {
  const mine = path.resolve(run('finding this folder', 'git', ['rev-parse', '--show-toplevel']).out);
  for (const folder of folders.slice(1)) {
    const cache = path.join(folder, 'godot', '.godot');
    if (!fs.existsSync(cache)) continue;
    if (path.resolve(folder) === mine) {
      if (!dry) fs.utimesSync(cache, new Date(), new Date());   // in use again: the next session's run must leave it alone
      continue;
    }
    try {
      const gitDir = path.resolve(folder, fs.readFileSync(path.join(folder, '.git'), 'utf8').replace(/^gitdir:/, '').trim());
      const used = [path.join(gitDir, 'index'), path.join(gitDir, 'logs', 'HEAD'), cache, path.join(cache, 'imported'),
        path.join(folder, 'godot', 'scripts')].map(f => fs.statSync(f, { throwIfNoEntry: false })?.mtimeMs ?? 0);
      if (Date.now() - Math.max(...used) < IDLE_DAYS * 24 * 60 * MIN) continue;
      if (!dry) fs.rmSync(cache, { recursive: true, force: true });
      console.log(`${dry ? 'would delete' : 'deleted'} the idle import cache of ${path.basename(folder)}`);
    } catch (e) {
      console.error(`could not delete ${cache}: ${e.message}`);   // the refresh itself is done
    }
  }
}

// Stops here if another refresh is running; true if the last one was cut off.
// shortcut: another program can get a dead run's process id; then delete the file by hand, as the message says
function refusedOrCutOff() {
  if (!fs.existsSync(busy)) return false;
  const pids = fs.readFileSync(busy, 'utf8').split(/\s+/).filter(Boolean);
  const alive = pid => { try { process.kill(+pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } };
  if (!pids.some(alive)) return true;
  console.error(`ANOTHER REFRESH IS RUNNING (process ${pids.join(', ')}): nothing done.${here ? '' : ` Until it finishes, ${OLD}`}\nIf no refresh is running, delete ${busy}`);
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
    .filter(f => f.endsWith('.import') && !/^(\.godot|screenshots)\b/.test(f) && fs.existsSync(path.join(project, f.slice(0, -7))))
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
// Give its notes the new hash of each .import file that is finished here, or that another folder finished from the same
// source with the same settings; Godot still compares the source and the result itself. Returns how many were copied.
function keepFinished() {
  const file = notesFile(project);
  const old = notes(project);
  const saved = fs.existsSync(file) ? fs.statSync(file).mtimeMs : 0;
  const others = folders.map(f => path.join(f, 'godot')).filter(f => path.resolve(f) !== path.resolve(project) && fs.existsSync(notesFile(f)));
  const theirs = new Map();
  const hash = new Map();
  let copied = 0;
  for (const { src, dest, base } of imports()) {
    const settings = path.join(project, src + '.import');
    const text = fs.readFileSync(settings, 'utf8');
    const now = md5(fs.readFileSync(settings));
    // A model a script cuts up as it comes in: never another folder's, nor one older than the script. The settings can be the same and the
    // model still whole: that was copied into every folder, and the town's ground was drawn all at once (13 fps on Main Street).
    const script = text.match(/^import_script\/path="res:\/\/([^"]+)"/m)?.[1];
    if (script) {
      const age = f => fs.statSync(path.join(project, f), { throwIfNoEntry: false })?.mtimeMs ?? 0;
      if (age(base + '.md5') < Math.max(age(script), age(src + '.import'))) for (const f of ['.md5', '.scn']) fs.rmSync(path.join(project, base + f), { force: true });
      else hash.set(src, now);
      continue;
    }
    const source = `source_md5="${md5(fs.readFileSync(path.join(project, src)))}"`;
    const made = folder => fs.existsSync(path.join(folder, base + '.md5')) && fs.readFileSync(path.join(folder, base + '.md5'), 'utf8').includes(source)
      && dest.every(d => fs.existsSync(path.join(folder, d)));
    // Godot writes the .import file and then the .md5 one, so both newer than its notes: done by a cut-off import
    const sinceNotes = () => {
      const t = fs.statSync(settings).mtimeMs;
      return t > saved && fs.statSync(path.join(project, base + '.md5')).mtimeMs >= t;
    };
    if (made(project) && (!old.has(src) || old.get(src) === now || sinceNotes())) {
      hash.set(src, now);
      continue;
    }
    const from = dest.length && dest.every(d => d.startsWith('.godot/imported/')) && others.find(f => {
      if (!made(f)) return false;
      if (!theirs.has(f)) theirs.set(f, notes(f));
      return theirs.get(f).get(src) === now;
    });
    if (from) {
      fs.mkdirSync(path.join(project, '.godot', 'imported'), { recursive: true });
      for (const d of [...dest, base + '.md5']) fs.copyFileSync(path.join(from, d), path.join(project, d));
      hash.set(src, now);
      copied++;
    } else if (!made(project)) {
      // a changed model queues all its textures again by way of its old scene; without that scene it does not
      fs.rmSync(path.join(project, base + '.scn'), { force: true });
    }
  }
  if (saved) fs.writeFileSync(file, eachNote(project, (src, part) => {
    if (hash.has(src)) part[7] = part[7].split('<>').with(5, hash.get(src)).join('<>');
    return part.join('::');
  }));
  return copied;
}

function notesFile(folder) {
  return path.join(folder, '.godot', 'editor', 'filesystem_cache10');
}

// Each asset's .import hash in a folder's notes.
function notes(folder) {
  const found = new Map();
  if (fs.existsSync(notesFile(folder))) eachNote(folder, (src, part) => { found.set(src, part[7].split('<>')[5]); });
  return found;
}

// The notes with each file's line put through change(path, fields).
function eachNote(folder, change) {
  let dir = '';
  return fs.readFileSync(notesFile(folder), 'utf8').split('\n').map(line => {
    const part = line.split('::');
    if (line.startsWith('::')) dir = part[1].slice('res://'.length).replace(/\/?$/, '/').replace(/^\/$/, '');
    return line.startsWith('::') || part.length < 9 ? line : change(dir + part[0], part);
  }).join('\n');
}
