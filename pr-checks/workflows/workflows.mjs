// Pure rules of the `Workflows` check (ci#316): findings of zizmor and actionlint as count keys, compared with a
// baseline (a ratchet): a new finding fails, a fixed one must leave the baseline in the same change.

const clean = (path) => String(path ?? '').replace(/^\.\//, '');

/** Count keys `<file>:<rule>` of the JSON output of `zizmor --format json`. */
export function zizmorKeys(findings) {
  const keys = [];
  for (const finding of findings ?? []) {
    const location = (finding.locations ?? []).find((l) => l.symbolic?.kind === 'Primary') ?? finding.locations?.[0];
    const key = location?.symbolic?.key?.Local;
    keys.push(`${clean(key?.given_path ?? key?.verbatim_path ?? 'unknown')}:${finding.ident}`);
  }
  return keys;
}

/** Count keys `<file>:actionlint:<kind>` of `actionlint -format '{{json .}}'`. */
export function actionlintKeys(errors) {
  return (errors ?? []).map((e) => `${clean(e.filepath)}:actionlint:${e.kind ?? 'unknown'}`);
}

/** Key -> number of findings, keys sorted. */
export function countKeys(keys) {
  const counts = {};
  for (const key of [...keys].sort()) counts[key] = (counts[key] ?? 0) + 1;
  return counts;
}

/**
 * `added`: more findings than the baseline allows (fix them; a baseline entry needs the owner's sign-off).
 * `stale`: fewer findings than the baseline lists (lower the baseline in the same change).
 */
export function compare(current, baseline) {
  const added = [];
  const stale = [];
  for (const key of new Set([...Object.keys(current), ...Object.keys(baseline)])) {
    const now = current[key] ?? 0;
    const before = baseline[key] ?? 0;
    if (now > before) added.push({ key, now, before });
    else if (now < before) stale.push({ key, now, before });
  }
  const byKey = (a, b) => a.key.localeCompare(b.key);
  return { added: added.sort(byKey), stale: stale.sort(byKey) };
}

/** Parses a baseline file; a number below 1 or a non-object is an error. */
export function parseBaseline(text) {
  const data = JSON.parse(text);
  if (data === null || typeof data !== 'object' || Array.isArray(data)) throw new Error('the baseline must be a JSON object');
  for (const [key, value] of Object.entries(data)) {
    if (!Number.isInteger(value) || value < 1) throw new Error(`the baseline count of ${key} must be a positive integer`);
  }
  return data;
}
