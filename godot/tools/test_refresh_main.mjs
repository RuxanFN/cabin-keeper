// Which import caches refresh_main.mjs deletes, tried on a throwaway repository: node godot/tools/test_refresh_main.mjs
import assert from 'node:assert';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const script = path.join(import.meta.dirname, 'refresh_main.mjs');
const tmp = fs.realpathSync.native(fs.mkdtempSync(path.join(os.tmpdir(), 'refresh-main-')));
const main = path.join(tmp, 'main');
const wt = name => path.join(tmp, name);
const cache = folder => path.join(folder, 'godot', '.godot');
const git = (...a) => execFileSync('git', ['-C', main, '-c', 'user.name=t', '-c', 'user.email=t@t', ...a], { encoding: 'utf8' }).trim();
const refresh = (from, ...a) => execFileSync(process.execPath, [script, ...a], { cwd: from, encoding: 'utf8' });

function age(name) {
  const gitDir = path.join(main, '.git', 'worktrees', name);
  const old = new Date(Date.now() - 3 * 24 * 3600_000);
  for (const f of [path.join(gitDir, 'index'), path.join(gitDir, 'logs', 'HEAD'), path.join(wt(name), 'godot', 'scripts'), path.join(cache(wt(name)), 'imported'), cache(wt(name))]) fs.utimesSync(f, old, old);
}

try {
  fs.mkdirSync(path.join(main, 'godot', 'scripts'), { recursive: true });
  fs.writeFileSync(path.join(main, 'godot', 'scripts', 'a.gd'), '');
  fs.writeFileSync(path.join(main, '.gitignore'), '.godot/\ncolliders.res\n');
  git('init', '-q', '-b', 'main');
  git('add', '.');
  git('commit', '-q', '-m', 'one');
  git('init', '-q', '--bare', path.join(tmp, 'origin'));
  git('remote', 'add', 'origin', path.join(tmp, 'origin'));
  git('push', '-q', 'origin', 'main');
  for (const n of ['idle', 'busy', 'mine']) git('worktree', 'add', '-q', '-b', n, wt(n));
  for (const f of [main, wt('idle'), wt('busy'), wt('mine')]) fs.mkdirSync(path.join(cache(f), 'imported'), { recursive: true });
  fs.mkdirSync(path.join(main, 'godot', 'data'));
  fs.writeFileSync(path.join(main, 'godot', 'data', 'colliders.res'), '');
  for (const n of ['idle', 'busy', 'mine']) age(n);
  fs.writeFileSync(path.join(wt('busy'), 'godot', 'scripts', 'b.gd'), '');   // an edit that is not committed

  // main not refreshed yet: the caches may still be needed to copy from
  assert(!refresh(wt('mine'), '--dry').includes('idle import cache'));
  fs.writeFileSync(path.join(cache(main), 'refreshed'), git('rev-parse', 'HEAD'));

  assert.match(refresh(wt('mine'), '--dry'), /would delete the idle import cache of idle/);
  assert(fs.existsSync(cache(wt('idle'))), '--dry deletes nothing');

  refresh(wt('mine'));
  assert(!fs.existsSync(cache(wt('idle'))), 'idle one deleted');
  assert(fs.existsSync(path.join(wt('idle'), 'godot', 'scripts', 'a.gd')), 'its files stay');
  for (const f of [main, wt('busy'), wt('mine')]) assert(fs.existsSync(cache(f)), `${f} kept`);

  refresh(wt('busy'));
  assert(fs.existsSync(cache(wt('mine'))), 'a worktree that just ran the script counts as used');
  console.log('OK');
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}
