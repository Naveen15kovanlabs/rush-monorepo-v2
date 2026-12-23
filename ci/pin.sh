#!/usr/bin/env bash
# Run only after a successful validated dispatch. Never run child code here.
set -euo pipefail
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git -C "$CHILD_PATH" fetch origin "refs/heads/$CHILD_BRANCH"
git -C "$CHILD_PATH" merge-base --is-ancestor "$CHILD_SHA" FETCH_HEAD
for attempt in {1..8}; do
  git fetch origin refs/heads/main
  base=$(git rev-parse FETCH_HEAD)
  # Concurrent gitlink updates are fine; a changed build contract needs a fresh run.
  git diff --quiet "$GITHUB_SHA" "$base" -- . ':(exclude)apps/*' || {
    echo 'Parent configuration changed. Redispatch against current main.' >&2
    exit 1
  }
  old=$(git rev-parse "$base:$CHILD_PATH")
  git -C "$CHILD_PATH" cat-file -e "$old^{commit}" 2>/dev/null || git -C "$CHILD_PATH" fetch origin "refs/heads/$CHILD_BRANCH"
  if git -C "$CHILD_PATH" merge-base --is-ancestor "$CHILD_SHA" "$old"; then
    echo 'Already pinned at this commit or a descendant.'
    exit 0
  fi
  git -C "$CHILD_PATH" merge-base --is-ancestor "$old" "$CHILD_SHA" || {
    echo 'Divergent or unavailable pin; reconcile manually.' >&2
    exit 1
  }
  git read-tree "$base"
  git update-index --cacheinfo "160000,$CHILD_SHA,$CHILD_PATH"
  tree=$(git write-tree)
  commit=$(git commit-tree "$tree" -p "$base" -m "Pin $CHILD_PATH to $CHILD_SHA")
  if git push origin "$commit:refs/heads/main"; then exit 0; fi
  sleep "$((attempt + RANDOM % 4))"
done
exit 1
