export const meta = {
  name: 'improve',
  description: 'Implement→adversarial-review pipeline: one PR per task via Opus subagents',
  whenToUse:
    'Delegated implementation of scouted, disjoint task specs; used by the /improve skill',
  phases: [
    { title: 'Implement', detail: 'one implementer per task in its own worktree' },
    { title: 'Review', detail: 'adversarial review + small fixes in the same worktree' },
  ],
}

// args: { tasks: [{ slug, task, reviewNote? }, ...] }
//   slug       names the worktree (improve-<slug>), branch (improve/<slug>) and test DB suffix
//   task       the full task brief (may point at a spec file the orchestrator wrote)
//   reviewNote extra context for the reviewer (what to independently verify)
// Some harness routes deliver args as a JSON string rather than a parsed value.
const raw = typeof args === 'string' ? JSON.parse(args) : args
const input = raw && raw.tasks ? raw : { tasks: raw }
if (!Array.isArray(input.tasks) || input.tasks.length === 0) {
  throw new Error('improve: pass args = { tasks: [{ slug, task }, ...] }')
}

const IMPL = {
  type: 'object',
  required: ['pr_url', 'branch', 'worktree', 'test_env_number', 'verify_pass', 'summary'],
  properties: {
    pr_url: { type: 'string' },
    branch: { type: 'string' },
    worktree: { type: 'string' },
    test_env_number: { type: 'string' },
    verify_pass: { type: 'boolean' },
    summary: { type: 'string' },
    notes: { type: 'string' },
  },
}
const REVIEW = {
  type: 'object',
  required: ['verdict', 'reasons'],
  properties: {
    verdict: { type: 'string', enum: ['approve', 'reject'] },
    reasons: { type: 'string' },
    fixed: { type: 'string' },
  },
}

phase('Implement')
const results = await pipeline(
  input.tasks,
  (t) =>
    agent(`Task slug: ${t.slug}\n\n${t.task}`, {
      label: `impl:${t.slug}`,
      phase: 'Implement',
      agentType: 'implementer',
      schema: IMPL,
    }),
  (impl, t) => {
    if (!impl || !impl.verify_pass) return { impl, review: null }
    return agent(
      `Review the PR in worktree ${impl.worktree} (branch ${impl.branch}, PR ${impl.pr_url}, TEST_ENV_NUMBER=${impl.test_env_number}).\n\nThe task it implements:\n${t.task}\n${t.reviewNote ? '\nWhat to verify independently: ' + t.reviewNote : ''}`,
      { label: `review:${t.slug}`, phase: 'Review', agentType: 'reviewer', schema: REVIEW }
    ).then((review) => ({ impl, review }))
  }
)

return results
