// Entry of the `Workflows` check: node check.mjs --zizmor <json> --actionlint <json> --baseline <file> [--init]
import { readFileSync, writeFileSync, existsSync, appendFileSync } from 'node:fs';
import { actionlintKeys, compare, countKeys, parseBaseline, zizmorKeys } from './workflows.mjs';

const args = process.argv.slice(2);
const value = (name) => args[args.indexOf(name) + 1];
const read = (file) => JSON.parse(readFileSync(file, 'utf8') || '[]');

const current = countKeys([...zizmorKeys(read(value('--zizmor'))), ...actionlintKeys(read(value('--actionlint')))]);
const baselineFile = value('--baseline');
const summary = (text) => process.env.GITHUB_STEP_SUMMARY && appendFileSync(process.env.GITHUB_STEP_SUMMARY, `### Workflows\n\n${text}\n`);
const fail = (message) => {
  console.log(`::error::${message.split('\n')[0]}`);
  console.log(message);
  summary(message);
  process.exit(1);
};

if (args.includes('--init')) {
  writeFileSync(baselineFile, `${JSON.stringify(current, null, 2)}\n`);
  console.log(`Wrote ${baselineFile} with ${Object.keys(current).length} entries.`);
  process.exit(0);
}

if (!existsSync(baselineFile)) {
  fail(`Baseline ${baselineFile} is missing: run the check with --init once and commit the file (an empty {} when the workflows are clean).`);
}
let baseline;
try {
  baseline = parseBaseline(readFileSync(baselineFile, 'utf8'));
} catch (error) {
  fail(`Baseline ${baselineFile} is invalid: ${error.message}`);
}

const { added, stale } = compare(current, baseline);
const line = (e) => `- ${e.key}: ${e.now} found, baseline ${e.before}`;
const problems = [];
if (added.length) problems.push(`New findings (fix them; a baseline entry needs the sign-off of the owner):\n${added.map(line).join('\n')}`);
if (stale.length) problems.push(`Fixed findings still in the baseline (remove them from ${baselineFile} in this change):\n${stale.map(line).join('\n')}`);
if (problems.length) fail(`The workflows differ from the baseline.\n\n${problems.join('\n\n')}`);

const text = `No new finding; ${Object.keys(baseline).length} baseline entries left.`;
console.log(text);
summary(text);
