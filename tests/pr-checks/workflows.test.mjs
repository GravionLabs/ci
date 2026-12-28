import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, readFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { actionlintKeys, compare, countKeys, parseBaseline, zizmorKeys } from '../../pr-checks/workflows/workflows.mjs';

const finding = (ident, path) => ({
  ident,
  locations: [{ symbolic: { kind: 'Primary', key: { Local: { given_path: path } } } }],
});

test('zizmor findings become <file>:<rule> keys without line numbers', () => {
  const keys = zizmorKeys([finding('artipacked', './.github/workflows/a.yml'), finding('github-app', '.github/workflows/b.yml')]);
  assert.deepEqual(keys, ['.github/workflows/a.yml:artipacked', '.github/workflows/b.yml:github-app']);
});

test('a zizmor finding without a primary location uses the first one', () => {
  const keys = zizmorKeys([{ ident: 'x', locations: [{ symbolic: { kind: 'Related', key: { Local: { verbatim_path: './a.yml' } } } }] }]);
  assert.deepEqual(keys, ['a.yml:x']);
});

test('actionlint errors become <file>:actionlint:<kind> keys', () => {
  assert.deepEqual(actionlintKeys([{ filepath: '.github/workflows/a.yml', kind: 'expression', line: 3 }]), ['.github/workflows/a.yml:actionlint:expression']);
});

test('countKeys counts and sorts', () => {
  assert.deepEqual(countKeys(['b', 'a', 'b']), { a: 1, b: 2 });
});

test('compare: equal passes, a new finding or a higher count is added, a fixed one is stale', () => {
  assert.deepEqual(compare({ a: 1 }, { a: 1 }), { added: [], stale: [] });
  assert.deepEqual(compare({ a: 1, b: 1 }, { a: 1 }).added, [{ key: 'b', now: 1, before: 0 }]);
  assert.deepEqual(compare({ a: 3 }, { a: 2 }).added, [{ key: 'a', now: 3, before: 2 }]);
  assert.deepEqual(compare({ a: 1 }, { a: 2, b: 1 }).stale, [{ key: 'a', now: 1, before: 2 }, { key: 'b', now: 0, before: 1 }]);
});

test('parseBaseline accepts an object of positive counts only', () => {
  assert.deepEqual(parseBaseline('{"a:b":2}'), { 'a:b': 2 });
  assert.throws(() => parseBaseline('[]'), /JSON object/);
  assert.throws(() => parseBaseline('{"a":0}'), /positive integer/);
});

// the entry point, as the composite action runs it
const CHECK = join(import.meta.dirname, '../../pr-checks/workflows/check.mjs');
function baselineFile(text) {
  const file = join(mkdtempSync(join(tmpdir(), 'wf-base-')), 'baseline.json');
  writeFileSync(file, text);
  return file;
}
function run({ zizmor = [], actionlint = [], baseline, init = false }) {
  const dir = mkdtempSync(join(tmpdir(), 'wf-'));
  writeFileSync(join(dir, 'z.json'), JSON.stringify(zizmor));
  writeFileSync(join(dir, 'a.json'), JSON.stringify(actionlint));
  const file = join(dir, 'baseline.json');
  if (baseline !== undefined) writeFileSync(file, baseline);
  const result = spawnSync('node', [CHECK, '--zizmor', join(dir, 'z.json'), '--actionlint', join(dir, 'a.json'), '--baseline', file, ...(init ? ['--init'] : [])], { encoding: 'utf8' });
  return { ...result, file };
}

test('check: clean workflows and an empty baseline pass', () => {
  assert.equal(run({ baseline: '{}' }).status, 0);
});

test('check: a new finding fails and names the key', () => {
  const r = run({ zizmor: [finding('artipacked', '.github/workflows/a.yml')], baseline: '{}' });
  assert.equal(r.status, 1);
  assert.match(r.stdout, /New findings/);
  assert.match(r.stdout, /a\.yml:artipacked: 1 found, baseline 0/);
});

test('check: a fixed finding that stays in the baseline fails', () => {
  const r = run({ baseline: '{".github/workflows/a.yml:artipacked":1}' });
  assert.equal(r.status, 1);
  assert.match(r.stdout, /Fixed findings still in the baseline/);
});

test('check: a missing baseline fails with the way to create it', () => {
  const r = run({});
  assert.equal(r.status, 1);
  assert.match(r.stdout, /--init/);
});

test('check: --init writes the baseline from the findings, then the check passes', () => {
  const r = run({ zizmor: [finding('artipacked', 'a.yml'), finding('artipacked', 'a.yml')], init: true });
  assert.equal(r.status, 0);
  assert.deepEqual(JSON.parse(readFileSync(r.file, 'utf8')), { 'a.yml:artipacked': 2 });
});

// the lint step, with stand-ins for the two tools, under the shell options of a GitHub `run:` step
const LINT = join(import.meta.dirname, '../../pr-checks/workflows/lint.sh');
const ERROR = { filepath: '.github/workflows/a.yml', kind: 'runner-label', line: 3 };
function lint({ zizmor = { out: '[]', status: 0 }, actionlint = { out: '[]', status: 0 } } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'wf-lint-'));
  const stub = (name, { out, status }) => {
    writeFileSync(join(dir, `${name}.out`), out);
    writeFileSync(join(dir, name), `#!/bin/sh\ncat "$0.out"\nexit ${status}\n`, { mode: 0o755 });
  };
  stub('zizmor', zizmor);
  stub('actionlint', actionlint);
  const out = join(dir, 'out');
  const output = join(dir, 'github-output');
  const result = spawnSync('bash', ['--noprofile', '--norc', '-e', '-o', 'pipefail', LINT], {
    encoding: 'utf8',
    env: { ...process.env, PATH: `${dir}${delimiter}${process.env.PATH}`, TOOLS: dir, OUT: out, GITHUB_OUTPUT: output },
  });
  return { ...result, out, output: existsSync(output) ? readFileSync(output, 'utf8') : '' };
}

test('lint: no findings passes and hands the result directory on', () => {
  const r = lint();
  assert.equal(r.status, 0);
  assert.equal(r.output, `out=${r.out}\n`);
});

test('lint: an actionlint finding that is not in the baseline reaches the check, which fails and names it', () => {
  const r = lint({ actionlint: { out: JSON.stringify([ERROR]), status: 1 } });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  const checked = spawnSync('node', [CHECK, '--zizmor', join(r.out, 'zizmor.json'), '--actionlint', join(r.out, 'actionlint.json'), '--baseline', baselineFile('{}')], { encoding: 'utf8' });
  assert.equal(checked.status, 1);
  assert.match(checked.stdout, /a\.yml:actionlint:runner-label: 1 found, baseline 0/);
});

test('lint: a failing tool ends the step and is named with its status', () => {
  for (const [tool, status] of [['zizmor', 1], ['zizmor', 3], ['actionlint', 2], ['actionlint', 3]]) {
    const r = lint({ [tool]: { out: '', status } });
    assert.equal(r.status, 1);
    assert.match(r.stdout, new RegExp(`::error::${tool} failed with status ${status}`));
    assert.equal(r.output, '');
  }
});

test('lint: actionlint status 1 without any output is a failure, not a clean result', () => {
  const r = lint({ actionlint: { out: '', status: 1 } });
  assert.equal(r.status, 1);
  assert.match(r.stdout, /actionlint failed with status 1/);
});

test('the step "Lint the workflows" of the action runs lint.sh', () => {
  const action = readFileSync(join(import.meta.dirname, '../../pr-checks/workflows/action.yml'), 'utf8');
  assert.match(action, /name: Lint the workflows[\s\S]*run: bash "\$ACTION_PATH\/lint\.sh"/);
});
