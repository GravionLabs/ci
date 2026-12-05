import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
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
