import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(__dirname, '..', '..');

/** Budget of the skill `agents-md` of GravionLabs/skills. */
const ROOT_BUDGET = 8000;
/** An AGENTS.md in a folder holds only the rules for the work in it. */
const NESTED_BUDGET = 2000;
/** Not instructions of this repository. */
const NOT_INSTRUCTIONS = /(^|\/)(fixtures|templates|skills)\//;

/** Every AGENTS.md that git has or would add, outside fixtures, templates and skills. */
const agentsFiles = execFileSync('git', ['ls-files', '-z', '--cached', '--others', '--exclude-standard'], {
  cwd: root,
  encoding: 'utf8',
  maxBuffer: 64 * 1024 * 1024,
})
  .split('\0')
  .filter((file) => file === 'AGENTS.md' || file.endsWith('/AGENTS.md'))
  .filter((file) => !NOT_INSTRUCTIONS.test(file) && existsSync(join(root, file)));

describe('AGENTS.md', () => {
  it('exists at the root', () => {
    expect(agentsFiles).toContain('AGENTS.md');
  });

  it.each(agentsFiles)('%s stays within its budget', (file) => {
    // code points, not bytes or UTF-16 units
    const { length } = [...readFileSync(join(root, file), 'utf8')];
    expect(length).toBeLessThanOrEqual(file === 'AGENTS.md' ? ROOT_BUDGET : NESTED_BUDGET);
  });

  it('has no reference files in docs/agents-md-refs/', () => {
    // A rule goes into the AGENTS.md of the folder it holds for.
    expect(existsSync(join(root, 'docs', 'agents-md-refs'))).toBe(false);
  });
});
