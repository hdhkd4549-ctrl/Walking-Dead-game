#!/bin/bash
# usage: ci/run.sh "message"  -- commit, push, wait for the run, print the log
set -e
git add -A
git commit -qm "$1

Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01TcRbayFreQJr1yNPWDGvHk"
git push -q
sha=$(git rev-parse --short HEAD)
for i in $(seq 1 110); do
  sleep 5
  git fetch -q origin crimson-results 2>/dev/null || continue
  if git log -1 --format=%s FETCH_HEAD | grep -q "$sha"; then git show FETCH_HEAD:out/job.log; exit 0; fi
done
echo "timed out waiting for $sha"; exit 1
