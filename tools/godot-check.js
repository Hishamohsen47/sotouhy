const { spawnSync } = require('node:child_process');
const { mkdirSync, mkdtempSync, rmSync } = require('node:fs');
const { tmpdir } = require('node:os');
const path = require('node:path');
const { performance } = require('node:perf_hooks');

const presets = ['ardi', 'sinai-oasis', 'second-night-receipt', 'lantern-maze'];
const [mode = 'quick', preset, seed] = process.argv.slice(2);
if (!['quick', 'flow', 'fuzz', 'full', 'play'].includes(mode) || (mode === 'play' && !presets.includes(preset)) ||
    (seed !== undefined && (mode !== 'play' || preset !== 'lantern-maze' || !/^[1-9][0-9]{0,8}$/.test(seed)))) {
  console.error('Usage: node tools/godot-check.js quick|flow|fuzz|full|play <ardi|sinai-oasis|second-night-receipt|lantern-maze> [seed]');
  process.exit(2);
}

const project = path.resolve(__dirname, '../godot');
const executable = process.env.GODOT_BIN || 'godot';
const profile = mkdtempSync(path.join(tmpdir(), 'sotouhy-godot-'));
const env = { ...process.env, APPDATA: profile, XDG_DATA_HOME: profile, XDG_CONFIG_HOME: profile, XDG_CACHE_HOME: profile, SOTOUHY_PLAYTEST_PROFILE: profile };
mkdirSync(path.join(profile, 'Godot'));
const started = performance.now();

function run(label, args, success, interactive = false) {
  const start = performance.now();
  const result = spawnSync(executable, ['--path', project, ...args], {
    env, encoding: 'utf8', stdio: interactive ? 'inherit' : 'pipe', maxBuffer: 8 * 1024 * 1024,
    timeout: 300000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  if (output) process.stdout.write(output);
  console.log(label + ': ' + ((performance.now() - start) / 1000).toFixed(1) + 's');
  if (result.error) throw result.error;
  if (result.status !== 0 || /SCRIPT ERROR:|Parse Error:/.test(output) || (success && !success.test(output))) {
    throw new Error(label + ' failed (exit ' + result.status + ')');
  }
}

const resultLine = /\b[1-9]\d* passed, 0 failed\b/;
const playtest = 'res://tests/playtest.tscn';
try {
  run('Import', ['--headless', '--import']);
  if (mode === 'quick' || mode === 'full') {
    run('Unit checks', ['--headless', '--script', 'res://tests/run_tests.gd'], resultLine);
    for (const name of presets) {
      run('Preset ' + name, ['--headless', playtest, '--', name, '--smoke'], /Playtest ready:/);
    }
  }
  if (mode === 'flow' || mode === 'full') run('Campaign flow', ['--headless', 'res://tests/flow_test.tscn'], resultLine);
  if (mode === 'fuzz' || mode === 'full') run('Random play', ['--headless', 'res://tests/fuzz_test.tscn'], resultLine);
  if (mode === 'play') run('Playtest ' + preset, [playtest, '--', preset, ...(seed === undefined ? [] : [seed])], null, true);
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
} finally {
  rmSync(profile, { recursive: true, force: true });
  console.log('Total: ' + ((performance.now() - started) / 1000).toFixed(1) + 's');
}
