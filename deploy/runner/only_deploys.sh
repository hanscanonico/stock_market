#!/bin/bash
# The runner on the production host starts this before each job. Set up by bin/setup_runner.
case "$GITHUB_EVENT_NAME $GITHUB_REPOSITORY $GITHUB_REF" in
  "push hanscanonico/stock_market refs/heads/master") exit 0 ;;
  # Asked for by bin/merge_update.
  "workflow_dispatch hanscanonico/stock_market refs/heads/master") exit 0 ;;
esac

echo "This runner only deploys master."
# After a failed check, the runner still starts the steps marked always(): ending its worker ends the job.
kill -KILL "$PPID"
exit 1
