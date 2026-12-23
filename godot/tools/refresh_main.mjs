// Brings the main folder up to date so new worktrees copy a current import cache (.worktreeinclude): pulls main, copies the
// models, imports, bakes the colliders. Does nothing if that was already done for the newest commit.
// Run from any worktree: node godot/tools/refresh_main.mjs [--dry]. Close the game first. GODOT=<path> picks another Godot.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const MIN = 60_000;
const godot = process.env.GODOT || (process.platform === 'win32' ? 'godot_console' : 'godot');
const dry = process.argv.includes('--dry');

function run(what, cmd, args, { cwd, timeout = 5 * MIN } = {}) {
  const t0 = Date.now();
  const r = spawnSync(cmd, args, { cwd, timeout, encoding: 'utf8', maxBuffer: 1 << 28 });
  const out = (r.stdout || '') + (r.stderr || '');
  if (r.error || r.status !== 0) {
    console.error(`${what} FAILED (${r.error ? r.error.message : 'exit ' + r.status})\n${out.slice(-2000)}`);
    process.exit(1);
  }
  return { out: out.trim(), secs: Math.round((Date.now() - t0) / 1000) };
}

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
const baked = path.join(main, 'godot', 'data', 'colliders.res');
if (done === want && git('rev-parse', 'HEAD') === want && fs.existsSync(baked)) {
  console.log(`${main} is up to date (${want.slice(0, 8)})`);
  process.exit(0);
}
console.log(`${main}: ${git('rev-list', '--count', 'HEAD..origin/main')} new commits, last refreshed at ${done.slice(0, 8) || 'never'}`);
if (dry) process.exit(0);

git('merge', '--ff-only', '-q', 'origin/main');   // stops, changing nothing, rather than overwrite local edits
const project = path.join(main, 'godot');
run('copying the models', process.execPath, [path.join(project, 'tools', 'sync_assets.mjs')]);
const imp = run('import', godot, ['--path', project, '--headless', '--audio-driver', 'Dummy', '--import'], { timeout: 45 * MIN });
console.log(`imported in ${imp.secs} s`);
const bake = run('collider bake', godot, ['--headless', '--audio-driver', 'Dummy', '--path', project, '--', '--inn', '--bake-colliders'], { timeout: 10 * MIN });
if (!bake.out.includes('colliders baked: OK')) {
  console.error('collider bake FAILED\n' + bake.out.slice(-2000));
  process.exit(1);
}
console.log(`colliders baked in ${bake.secs} s`);
fs.writeFileSync(stamp, want);
console.log(`${main} is up to date (${want.slice(0, 8)})`);
