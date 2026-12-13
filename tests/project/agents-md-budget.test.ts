import { readdirSync, readFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

const root = join(__dirname, '..', '..');
const refsDir = join(root, 'docs', 'agents-md-refs');
const agents = readFileSync(join(root, 'AGENTS.md'), 'utf8');

/** Budget of the skill `agents-md` of GravionLabs/skills. */
const BUDGET = 8000;

describe('AGENTS.md', () => {
  it(`has at most ${BUDGET} characters`, () => {
    // code points, not bytes or UTF-16 units
    expect([...agents].length).toBeLessThanOrEqual(BUDGET);
  });

  it('names every file under docs/agents-md-refs/', () => {
    const refs = readdirSync(refsDir, { recursive: true, withFileTypes: true })
      .filter((entry) => entry.isFile())
      .map((entry) => relative(root, join(entry.parentPath, entry.name)).split(sep).join('/'));

    expect(refs.length).toBeGreaterThan(0);
    expect(refs.filter((ref) => !agents.includes(ref))).toEqual([]);
  });
});
