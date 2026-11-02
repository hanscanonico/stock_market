---
name: ship-ticket
description: Take one Linear ticket labelled ready-for-schedule-task from the queue to merged and deployed, unattended. The scheduled routine reads this file.
disable-model-invocation: true
---

# Ship one ticket

One run ships at most one ticket, unattended. You make every decision yourself; a decision you cannot make ends in a **hand-back**. The routine prompt holds the owner's merge authorization and the report address; this file holds the procedure.

Steps 3 to 6 are `/mattpocock-skills:implement`. Plugins do not load in cloud sessions, so `upstream/` holds verbatim copies of the skills it calls, from `mattpocock/skills@49dd158`. Where those files say to ask the user, decide and record the decision in the PR. Where they name a skill absent here, carry on without it.

## This VM

- `~/.claude` config is absent, so the owner's rules live here. Before the first commit, run `git config user.name hanscanonico` and `git config user.email hacanonico@gmail.com`; the default identity is `Claude`. Commit messages are subject and body only, with no trailer or session link. Every `Agent` call passes `model: "opus"`.
- If `DATABASE_USERNAME` is unset, run `CLAUDE_ENV_FILE=/tmp/session_env bin/cloud_setup` once and begin later Bash commands with `source /tmp/session_env &&`.
- `origin/master` can lag: `git fetch origin master` before using it.
- GitHub is REST only, through `gh api repos/hanscanonico/stock_market/...`. `gh pr`, `gh issue`, search endpoints and remote branch deletion are refused.
- Read CI logs with `mcp__github__get_job_logs` (`return_content: true`, `tail_lines: 200`). The `gh api` log route redirects to a blocked host.
- Linear tools are named `mcp__Linear__*` here.
- Chrome and a matching chromedriver are on `PATH`, so `js: true` specs run here. Production is unreachable from this VM.

## 1. Pick

`list_issues` with team `Stock Market` and label `ready-for-schedule-task`. The label alone queues a ticket, so drop only status types `completed`, `canceled` and `duplicate`. Walk them by priority (Urgent, High, Medium, Low, None), then oldest. The ticket is the first whose `get_issue` (`includeRelations: true`) shows every `blockedBy` issue completed.

No ticket: end the run with the message `queue empty`, with no email and no other write.

## 2. Claim

As the first write, `save_issue` with `state: "In Progress"` and `removeLabels: ["ready-for-schedule-task", "ready-for-human", "needs-info"]`. Note the previous state for a hand-back. The label is a one-shot token: a crashed or failed run stays stopped, and a person re-adding the label is the retry.

## 3. Read

Read the description and `list_comments`, and look at every embedded image with `extract_images`. Check the ticket's file references against current master; they drift.

Done when you can state the acceptance bar in one sentence and one reading of the ticket fits. Several plausible readings, a product decision, or work already done: hand back as `needs-info`.

## 4. Implement

`git fetch origin master && git switch -c <gitBranchName> origin/master`. Linear links the PR through that branch name.

A retry finds that branch already on origin. Fetch it, check it out tracking origin, and finish only what the last hand-back comment lists. If `gh api "repos/hanscanonico/stock_market/pulls?head=hanscanonico:<gitBranchName>&state=open" --jq '.[0].number'` finds its PR, continue from there at step 7.

Work test-first per [upstream/tdd/tdd.md](upstream/tdd/tdd.md), choosing the seams yourself. Run single spec files as you go.

Gate before each commit: `bundle exec rubocop` on changed files, `bundle exec erb_lint` on changed views, `bundle exec rspec` on every spec touching the changed code. The whole suite runs in CI at step 8.

Commit with `git add <named files>`: the imperative subject ends in `(STO-<n>)`. This VM's Postgres 16 rewrites the `db/*structure.sql` dumps, so those stay out of the commit, except a migration's own lines in `db/structure.sql`.

A ticket that asks for a capture: take it with `page.save_screenshot` in a throwaway system spec, then attach it with `prepare_attachment_upload`, `curl -X PUT --data-binary @<file>` sending its signed headers within 60 seconds, and `create_attachment_from_upload`. A capture you cannot produce goes in the report and leaves the merge unaffected.

## 5. Review on two axes

Run [upstream/code-review.md](upstream/code-review.md) with fixed point `origin/master` and the ticket's text and comments as the spec. That skill only reports and no person reads this report, so you act on it: fix every hard violation and every spec finding; fix a judgement-call smell when it sits in code this diff wrote, otherwise list it in the PR. Re-run the gate and commit.

## 6. Open the PR

Push with `git push -u origin <branch>`. Write the body per [upstream/pr.md](upstream/pr.md) to `/tmp/pr_body.md`, then:

```sh
gh api -X POST repos/hanscanonico/stock_market/pulls -f title='<commit subject>' -f head=<branch> -f base=master -F body=@/tmp/pr_body.md --jq '.number, .html_url'
```

## 7. Adversarial review

`Agent` with `subagent_type: "reviewer"` and `run_in_background: false`. It edits files to prove the specs fail, so the working tree is its own until it returns. Give it the current directory as the worktree, the branch, the PR URL, no `TEST_ENV_NUMBER`, and the ticket's text and comments in full. Its verdict gates the merge, and it may push commits, so `git pull` afterwards.

Reject: fix its reasons, push, and run it once more. A second reject: hand back as `ready-for-human`.

Done when the latest verdict is approve.

## 8. Babysit CI

Run this poll and repeat it until the state starts with `completed`. CI takes 2 to 4 minutes. Each call stays under the 120-second Bash default, because a command moved to the background leaves the session idle and an idle VM pauses.

```sh
sha=$(git rev-parse HEAD)
for i in $(seq 1 9); do
  state=$(gh api "repos/hanscanonico/stock_market/actions/runs?head_sha=$sha&event=pull_request" \
    --jq '[.workflow_runs[] | select(.name == "CI")][0] | "\(.status) \(.conclusion) \(.id)"')
  case "$state" in "completed "*) break ;; esac
  sleep 10
done
echo "$state"
```

- **`null` after 5 minutes:** a conflicted PR gets no run. Check `gh api repos/hanscanonico/stock_market/pulls/<n> --jq .mergeable`, then `git merge origin/master`, resolve, push, poll.
- **Red:** list the failed jobs with `gh api repos/hanscanonico/stock_market/actions/runs/<id>/jobs --jq '.jobs[] | select(.conclusion == "failure") | [.id, .name] | @tsv'` and read their logs. Fix the root cause, keeping every spec's assertions at full strength. Gate, commit, push, poll. A failure unrelated to this diff gets `gh api -X POST repos/hanscanonico/stock_market/actions/runs/<id>/rerun-failed-jobs` instead. Three rounds, then hand back as `ready-for-human`.
- **A fix beyond specs and formatting** goes back through step 7 before polling again.
- **Green:** check `gh api "repos/hanscanonico/stock_market/compare/master...$sha" --jq .behind_by`. Non-zero: `git fetch origin master && git merge origin/master`, push, poll again. History on this branch only grows, so a rebase or force-push never comes up.

Done when the CI run for `HEAD` is `completed success` and `behind_by` is 0.

## 9. Merge

Write what and why, a few lines, to `/tmp/merge_message.txt`. Then run this as its own Bash call in exactly this form, which is what the routine's merge permission covers:

```sh
gh api -X PUT repos/hanscanonico/stock_market/pulls/<n>/merge -f merge_method=squash -f sha=<HEAD> -f commit_title='<PR title> (#<n>)' -F commit_message=@/tmp/merge_message.txt --jq .sha
```

The returned SHA is the merge commit. HTTP 405 or 409 mean the base or head moved: back to step 8. Any other refusal, a permission denial included, is a hand-back as `ready-for-human` that quotes the refusal. This call is the only way this run changes master.

## 10. Watch the deploy

Run the step 8 poll with `sha=<merge SHA>` and `event=push`. The deploy job lives in the CI workflow, so `completed success` means tested and deployed. It takes about 4 minutes, longer if another deploy is queued.

Any other conclusion is a failed deploy: put it in the report and leave master as it is. A person decides on a revert.

## 11. Close out

Linear's GitHub integration moves the ticket to Done on merge. Confirm with `get_issue`, and set `state: "Done"` if it did not move. `save_comment`: what changed, how it was verified, the PR link, the deploy result, and any acceptance item this VM could not meet.

## Hand-back

Comment on the ticket: what stopped you and exactly what a person must decide. Push any work and leave its PR open. Then `save_issue`:

- **`needs-info`**: `addLabels: ["needs-info"]`, state back to the noted previous state.
- **`ready-for-human`**: `addLabels: ["ready-for-human"]`, state `In Review` with a PR open, otherwise the noted previous state.

## Report

Send one email per run that claimed a ticket, to the address in the routine prompt. Subject: `ship-ticket STO-<n>: merged and deployed`, `ship-ticket STO-<n>: merged, DEPLOY FAILED`, or `ship-ticket STO-<n>: handed back (<reason>)`. Body: ticket link, PR link, reviewer verdict, CI rounds, deploy result, anything left undone. End the run with the same facts.
