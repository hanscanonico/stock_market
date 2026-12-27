#!/bin/bash
# The runner on the production host starts this before each job. Set up by bin/setup_runner.
if [ "$GITHUB_REPOSITORY $GITHUB_EVENT_NAME $GITHUB_REF" = "hanscanonico/stock_market push refs/heads/master" ]; then
  exit 0
fi

echo "This runner only takes jobs of a push to master."
# After a failed check, the runner still starts the steps marked always(): ending its worker ends the job.
kill -KILL "$PPID"
exit 1
