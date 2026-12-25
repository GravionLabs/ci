// One open issue per vulnerable package: Dependabot alerts in, issues out.
// In a public repository the issue makes the alert public, so its text holds only what the advisory publishes,
// plus the path of the manifest. No label is set: the owner releases the issue.

const SEVERITIES = ['critical', 'high', 'medium', 'low'];
const MAX_ENTRIES = 50; // keeps the body under the limit of an issue (65536 characters)
const CLOSE_MARKER = '<!-- dependabot-alert-issue:closed -->';
const CLOSE_COMMENT = `${CLOSE_MARKER}\nNo Dependabot alert for this package is open any more (fixed or dismissed).`;

export const marker = ({ ecosystem, name }) =>
  `<!-- dependabot-alert-issue:${encodeURIComponent(ecosystem)}/${encodeURIComponent(name)} -->`;

const MARKER_PATTERN = /<!-- dependabot-alert-issue:[^\s/]+\/[^\s/]+ -->/;

// Advisory text as a code span: no mention, issue reference or markup of it takes effect.
const code = (value) => `\`${String(value).replace(/`/g, "'").replace(/\s+/g, ' ').trim()}\``;

const rank = (severity) => {
  const index = SEVERITIES.indexOf(severity);
  return index === -1 ? SEVERITIES.length : index;
};

/** The open alerts grouped by package: marker -> { package, alerts (most severe first) }. */
export function groupByPackage(alerts) {
  const groups = new Map();
  for (const alert of alerts) {
    const pkg = alert.dependency.package;
    const key = marker(pkg);
    if (!groups.has(key)) groups.set(key, { pkg, alerts: [] });
    groups.get(key).alerts.push(alert);
  }
  for (const group of groups.values()) {
    group.alerts.sort((a, b) => rank(a.security_vulnerability.severity) - rank(b.security_vulnerability.severity));
  }
  return groups;
}

export function issueTitle({ pkg }) {
  return `Vulnerable dependency: ${pkg.name} (${pkg.ecosystem})`.slice(0, 256);
}

function entry(alert) {
  const { security_advisory: advisory, security_vulnerability: vulnerability, dependency } = alert;
  const id = advisory.ghsa_id;
  return [
    `### [${id}](https://github.com/advisories/${id})${advisory.cve_id ? ` (${advisory.cve_id})` : ''}`,
    '',
    code(advisory.summary),
    '',
    `- Severity: ${code(vulnerability.severity)}`,
    `- Vulnerable range: ${code(vulnerability.vulnerable_version_range)}`,
    `- Fixed version: ${vulnerability.first_patched_version ? code(vulnerability.first_patched_version.identifier) : 'none yet'}`,
    `- Manifest: ${code(dependency.manifest_path)}`,
  ].join('\n');
}

export function issueBody({ pkg, alerts }) {
  const entries = [...new Set(alerts.map(entry))];
  const more = entries.length - MAX_ENTRIES;
  return [
    marker(pkg),
    `Dependabot reports the ${code(pkg.ecosystem)} package ${code(pkg.name)} of this repository as vulnerable.`,
    ...entries.slice(0, MAX_ENTRIES),
    ...(more > 0 ? [`${more} more not listed.`] : []),
    'This issue lists the alerts that were open when it was created. It is closed once no alert of the package is open; keep its first line.',
  ].join('\n\n');
}

async function close({ github, owner, repo, issue_number }) {
  const comments = await github.paginate(github.rest.issues.listComments, { owner, repo, issue_number, per_page: 100 });
  // A run that commented but failed to close does not comment twice.
  if (!comments.at(-1)?.body?.startsWith(CLOSE_MARKER)) {
    await github.rest.issues.createComment({ owner, repo, issue_number, body: CLOSE_COMMENT });
  }
  await github.rest.issues.update({ owner, repo, issue_number, state: 'closed', state_reason: 'completed' });
}

/**
 * Every API error is thrown: a token without the permission, or alerts that are turned off, fail the run and are
 * never read as "no alerts" (which would close the issues).
 */
export default async function run({ github, context, core }) {
  const { owner, repo } = context.repo;
  // state=open leaves out what is fixed and what a person or a rule dismissed.
  const alerts = await github.paginate('GET /repos/{owner}/{repo}/dependabot/alerts', {
    owner,
    repo,
    state: 'open',
    per_page: 100,
  });
  const groups = groupByPackage(alerts);

  const issues = await github.paginate(github.rest.issues.listForRepo, { owner, repo, state: 'open', per_page: 100 });
  const tracked = new Map();
  for (const issue of issues) {
    // Only a bot's issue counts: anybody can write the marker into an issue of a public repository.
    if (issue.pull_request || issue.user?.type !== 'Bot') continue;
    const key = issue.body?.match(MARKER_PATTERN)?.[0];
    if (!key) continue;
    if (!tracked.has(key)) tracked.set(key, []);
    tracked.get(key).push(issue.number);
  }

  for (const [key, group] of groups) {
    if (tracked.has(key)) continue;
    const { data } = await github.rest.issues.create({ owner, repo, title: issueTitle(group), body: issueBody(group) });
    core.info(`Created #${data.number} for ${group.pkg.ecosystem}/${group.pkg.name}.`);
  }

  for (const [key, numbers] of tracked) {
    if (groups.has(key)) continue;
    for (const issue_number of numbers) {
      await close({ github, owner, repo, issue_number });
      core.info(`Closed #${issue_number}: no open alert.`);
    }
  }
}
