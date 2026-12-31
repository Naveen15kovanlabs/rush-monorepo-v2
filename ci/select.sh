#!/usr/bin/env bash
set -euo pipefail
apps=$(jq -c '[.projects[].projectFolder | split("/")[1]] | unique' rush.json)
case "$GITHUB_EVENT_NAME" in
  repository_dispatch)
    [[ "$CHILD_SHA" =~ ^[0-9a-f]{40}$ ]]
    [[ "$CHILD_PATH" =~ ^apps/[a-z0-9-]+$ ]]
    id=${CHILD_PATH#apps/}
    jq -e --arg id "$id" 'index($id) != null' <<<"$apps" >/dev/null
    url=$(git config -f .gitmodules "submodule.$CHILD_PATH.url")
    branch=$(git config -f .gitmodules "submodule.$CHILD_PATH.branch")
    [[ "$branch" == "$CHILD_BRANCH" ]]
    case "$url" in
      ../*.git) repo="$GITHUB_REPOSITORY_OWNER/${url#../}" ;;
      https://github.com/*.git) repo=${url#https://github.com/} ;;
      *) exit 1 ;;
    esac
    [[ "${repo%.git}" == "$CHILD_REPO" ]]
    apps=$(jq -cn --arg id "$id" '[$id]')
    ;;
  workflow_dispatch)
    if [[ "$TARGET" != all ]]; then
      apps=$(jq -ce --arg id "$TARGET" 'map(select(. == $id)) | select(length == 1)' <<<"$apps")
    fi
    ;;
  push|pull_request)
    # Missing history and unknown shared changes still build everything.
    if git cat-file -e "$BASE^{commit}" 2>/dev/null; then
      git diff --no-renames --name-only -z "$BASE" "$GITHUB_SHA" > "$RUNNER_TEMP/paths"
      selected='[]'
      while IFS= read -r -d '' path; do
        case "$path" in
          README.md|docs/*) continue ;;
        esac
        id=${path#apps/}
        if [[ "$path" != apps/* ]] || ! jq -e --arg id "$id" 'index($id) != null' <<<"$apps" >/dev/null; then
          selected=$apps
          break
        fi
        selected=$(jq -c --arg id "$id" '. + [$id]' <<<"$selected")
      done < "$RUNNER_TEMP/paths"
      apps=$selected
    fi
    ;;
  *) exit 1 ;;
esac
echo "apps=$apps" >> "$GITHUB_OUTPUT"

# Serialize publishers by the precise tag, even across manual and dispatch events.
revisions='{}'
for id in $(jq -r '.[]' <<<"$apps"); do
  sha=$(git rev-parse "$GITHUB_SHA:apps/$id")
  if [[ "$GITHUB_EVENT_NAME" == repository_dispatch ]]; then sha=$CHILD_SHA; fi
  revisions=$(jq -c --arg id "$id" --arg sha "$sha" '.[$id] = $sha' <<<"$revisions")
done
echo "revisions=$revisions" >> "$GITHUB_OUTPUT"
