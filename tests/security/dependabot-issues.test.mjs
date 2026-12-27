// security/dependabot-issues against a fake of the GitHub API. Run: node --test "tests/security/*.test.mjs"
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import run, { marker } from '../../security/dependabot-issues/run.mjs';

const alert = (name, { state = 'open', severity = 'high', ghsa = 'GHSA-aaaa-bbbb-cccc', fixed = '3.2.1', manifest = 'package-lock.json', ecosystem = 'npm', summary = 'Bad thing' } = {}) => ({
  state,
  dependency: { package: { ecosystem, name }, manifest_path: manifest },
  security_advisory: { ghsa_id: ghsa, cve_id: 'CVE-2026-0001', summary },
  security_vulnerability: {
    severity,
    vulnerable_version_range: '< 3.2.1',
    first_patched_version: fixed ? { identifier: fixed } : null,
  },
});

/** Fake of the endpoints the script uses; lists honour `state` as GitHub does and come in pages of two. */
function fakeGitHub({ alerts = [], issues = [], fail = {} } = {}) {
  const db = { alerts, issues, comments: new Map(), queries: [] };
  const failing = (name) => {
    if (fail[name]) throw Object.assign(new Error(fail[name]), { status: 403 });
  };
  let next = 100;
  const issue = (number) => db.issues.find((i) => i.number === number);
  const rest = {
    issues: {
      listForRepo: ({ state }) => db.issues.filter((i) => i.state === state),
      listComments: ({ issue_number }) => db.comments.get(issue_number) ?? [],
      create: async ({ title, body, ...extra }) => {
        failing('create');
        const created = { number: next++, title, body, state: 'open', user: { type: 'Bot' }, labels: [], extra };
        db.issues.push(created);
        return { data: created };
      },
      createComment: async ({ issue_number, body }) => {
        db.comments.set(issue_number, [...(db.comments.get(issue_number) ?? []), { body }]);
      },
      update: async ({ issue_number, state, state_reason }) => {
        failing('update');
        Object.assign(issue(issue_number), { state, state_reason });
      },
    },
  };
  const paginate = async (route, params) => {
    if (typeof route === 'function') return route(params);
    assert.equal(route, 'GET /repos/{owner}/{repo}/dependabot/alerts');
    db.queries.push(params);
    failing('alerts');
    return db.alerts.filter((a) => !params.state || a.state === params.state);
  };
  return { github: { rest, paginate }, db };
}

const context = { repo: { owner: 'o', repo: 'r' } };
const core = { info: () => {} };
const sync = (fake) => run({ github: fake.github, context, core });
const open = (fake) => fake.db.issues.filter((i) => i.state === 'open');

describe('create (criterion 1)', () => {
  it('creates one issue with severity, range, fixed version and manifest', async () => {
    const fake = fakeGitHub({ alerts: [alert('domutils', { severity: 'critical', manifest: 'web/package-lock.json' })] });
    await sync(fake);
    assert.equal(open(fake).length, 1);
    const [{ title, body }] = open(fake);
    assert.equal(title, 'Vulnerable dependency: domutils (npm)');
    for (const line of [
      '- Severity: `critical`',
      '- Vulnerable range: `< 3.2.1`',
      '- Fixed version: `3.2.1`',
      '- Manifest: `web/package-lock.json`',
      'https://github.com/advisories/GHSA-aaaa-bbbb-cccc',
    ]) assert.ok(body.includes(line), `missing: ${line}`);
  });

  it('says so when no fixed version exists', async () => {
    const fake = fakeGitHub({ alerts: [alert('domutils', { fixed: null })] });
    await sync(fake);
    assert.ok(open(fake)[0].body.includes('- Fixed version: none yet'));
  });

  it('creates one issue per package and ecosystem, listing every alert, most severe first', async () => {
    const fake = fakeGitHub({
      alerts: [
        alert('a', { severity: 'low', ghsa: 'GHSA-low' }),
        alert('a', { severity: 'critical', ghsa: 'GHSA-crit' }),
        alert('b'),
        alert('a', { ecosystem: 'pip' }),
      ],
    });
    await sync(fake);
    assert.equal(open(fake).length, 3);
    const { body } = open(fake)[0];
    assert.ok(body.indexOf('GHSA-crit') < body.indexOf('GHSA-low'));
  });

  it('keeps advisory text from mentioning anybody', async () => {
    const fake = fakeGitHub({ alerts: [alert('@scope/pkg', { summary: 'by @someone in `x`\nsee #1' })] });
    await sync(fake);
    const { body } = open(fake)[0];
    assert.ok(body.includes("`by @someone in 'x' see #1`"));
    assert.ok(body.includes('package `@scope/pkg`'));
  });

  it('bounds the body of a package with very many alerts', async () => {
    const alerts = Array.from({ length: 60 }, (_, i) => alert('a', { manifest: `p${i}/package.json` }));
    const fake = fakeGitHub({ alerts });
    await sync(fake);
    assert.ok(open(fake)[0].body.includes('10 more not listed.'));
    assert.ok(open(fake)[0].body.length < 65536);
  });
});

describe('no second issue (criterion 2)', () => {
  it('on a second run and on a further alert for the package', async () => {
    const fake = fakeGitHub({ alerts: [alert('domutils')] });
    await sync(fake);
    await sync(fake);
    fake.db.alerts.push(alert('domutils', { ghsa: 'GHSA-new', manifest: 'other/package.json' }));
    await sync(fake);
    assert.equal(fake.db.issues.length, 1);
  });

  it('when the body was edited around the marker', async () => {
    const fake = fakeGitHub({ alerts: [alert('domutils')] });
    await sync(fake);
    fake.db.issues[0].body = `Refined.\n\n${fake.db.issues[0].body}`;
    await sync(fake);
    assert.equal(fake.db.issues.length, 1);
  });

  it('ignores the marker in an issue of a person and in a pull request', async () => {
    const body = marker({ ecosystem: 'npm', name: 'domutils' });
    const fake = fakeGitHub({
      alerts: [alert('domutils')],
      issues: [
        { number: 1, state: 'open', body, user: { type: 'User' } },
        { number: 2, state: 'open', body, user: { type: 'Bot' }, pull_request: {} },
      ],
    });
    await sync(fake);
    assert.equal(open(fake).length, 3);
    fake.db.alerts.length = 0;
    await sync(fake);
    assert.deepEqual(open(fake).map((i) => i.number), [1, 2]);
  });
});

describe('close (criterion 3)', () => {
  it('closes the issue with a comment once no alert of the package is open', async () => {
    const fake = fakeGitHub({ alerts: [alert('a'), alert('a', { ghsa: 'GHSA-2' }), alert('b')] });
    await sync(fake);
    fake.db.alerts[0].state = 'fixed';
    await sync(fake);
    assert.equal(open(fake).length, 2, 'one alert of a is still open');
    fake.db.alerts[1].state = 'fixed';
    await sync(fake);
    assert.deepEqual(open(fake).map((i) => i.title), ['Vulnerable dependency: b (npm)']);
    const closed = fake.db.issues[0];
    assert.equal(closed.state_reason, 'completed');
    assert.match(fake.db.comments.get(closed.number)[0].body, /No Dependabot alert for this package is open/);
  });

  it('does not comment twice when closing failed before', async () => {
    const fail = {};
    const fake = fakeGitHub({ alerts: [alert('a')], fail });
    await sync(fake);
    fake.db.alerts.length = 0;
    fail.update = 'boom';
    await assert.rejects(sync(fake), /boom/);
    delete fail.update;
    await sync(fake);
    assert.equal(open(fake).length, 0);
    assert.equal(fake.db.comments.get(100).length, 1);
  });
});

describe('dismissed (criterion 4)', () => {
  it('asks for open alerts only: a dismissed one creates nothing and closes the issue', async () => {
    const fake = fakeGitHub({ alerts: [alert('a'), alert('b', { state: 'dismissed' }), alert('c', { state: 'auto_dismissed' })] });
    await sync(fake);
    assert.equal(fake.db.queries[0].state, 'open');
    assert.equal(fake.db.issues.length, 1);
    fake.db.alerts[0].state = 'dismissed';
    await sync(fake);
    assert.equal(open(fake).length, 0);
  });
});

describe('release by the owner (criterion 5)', () => {
  it('creates the issue without ready, agent:auto or any other label', async () => {
    const fake = fakeGitHub({ alerts: [alert('a')] });
    await sync(fake);
    assert.deepEqual(fake.db.issues[0].extra, { owner: 'o', repo: 'r' });
  });
});

describe('errors (criterion 6)', () => {
  it('fails on a missing permission for the alerts and changes nothing', async () => {
    const fail = {};
    const fake = fakeGitHub({ alerts: [alert('a')], fail });
    await sync(fake);
    fail.alerts = 'Resource not accessible by integration';
    await assert.rejects(sync(fake), /not accessible/);
    assert.equal(open(fake).length, 1);
    assert.equal(fake.db.comments.size, 0);
  });

  it('fails on a missing permission to write issues', async () => {
    const fake = fakeGitHub({ alerts: [alert('a')], fail: { create: 'Resource not accessible by integration' } });
    await assert.rejects(sync(fake), /not accessible/);
  });
});
