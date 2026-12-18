#!/usr/bin/env bash
# Weekly upstream sync for this fork. Never pushes to the themed branch: a clean merge goes out as a
# PR (the review gate your UPSTREAM_SYNC.md asks for), a conflicted merge becomes an issue.
# DRY_RUN=1 prints the gh/git-push calls instead of making them (used for local testing).
set -euo pipefail

THEME=${THEME_BRANCH:-claude-themed-ui}
UPSTREAM_URL=${UPSTREAM_URL:-https://github.com/jens-duttke/usage-monitor-for-claude.git}
DRY=${DRY_RUN:-}
# Files the sync guide says to read by hand before merging: credentials, network, deps, build, CI.
SENSITIVE='^(usage_monitor_for_claude/(api|cache|claude_cli|instance_id)\.py|requirements\.txt|usage_monitor_for_claude\.spec|build\.py|\.github/.*)$'

run() { if [ -n "$DRY" ]; then echo "[dry-run] $*"; else "$@"; fi; }

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "$UPSTREAM_URL"
git fetch --quiet upstream main
git fetch --quiet origin main "$THEME"

# main is a mirror of *reviewed* upstream: advance it only once the themed branch contains upstream's tip.
if git merge-base --is-ancestor origin/main upstream/main \
   && ! git merge-base --is-ancestor upstream/main origin/main \
   && git merge-base --is-ancestor upstream/main "origin/$THEME"; then
  run git push origin upstream/main:refs/heads/main \
    || echo "::warning::could not fast-forward main (a GITHUB_TOKEN push cannot touch .github/workflows); do it by hand"
fi

if git merge-base --is-ancestor upstream/main "origin/$THEME"; then
  echo "nothing new from upstream"
  exit 0
fi

up=$(git rev-parse upstream/main)
short=${up:0:7}
branch="sync/upstream-$short"

# One PR per upstream tip: skip if its branch already exists (PR open, merged or closed) or another sync PR is open.
if git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
  echo "$branch already exists on origin, skipping"; exit 0
fi
if [ -z "$DRY" ] && gh pr list --state open --base "$THEME" --json headRefName --jq '.[].headRefName' | grep -q '^sync/upstream-'; then
  echo "a sync PR is already open, skipping"; exit 0
fi

count=$(git rev-list --count "origin/$THEME..upstream/main")
changed=$(git diff --name-only "origin/$THEME...upstream/main")
sensitive=$(printf '%s\n' "$changed" | grep -E "$SENSITIVE" || true)
commits=$(git log --oneline --no-decorate "origin/$THEME..upstream/main" | head -50)

git switch -q -c "$branch" "origin/$THEME"
if ! git merge --no-ff --no-edit -m "merge upstream $short into $THEME" upstream/main >/dev/null; then
  conflicts=$(git diff --name-only --diff-filter=U)
  git merge --abort
  title="upstream sync $short: merge conflicts"
  body=$(printf 'Merging upstream `%s` into `%s` conflicts in:\n\n%s\n\nResolve by hand following the resolution table in UPSTREAM_SYNC.md (section 6).\n\nUpstream commits:\n\n```\n%s\n```\n' \
    "$short" "$THEME" "$(printf '%s\n' "$conflicts" | sed 's/^/- /')" "$commits")
  if [ -n "$DRY" ]; then printf '[dry-run] issue: %s\n%s\n' "$title" "$body"
  elif gh issue list --state all --limit 200 --json title --jq '.[].title' | grep -Fxq "$title"; then echo "issue already filed"
  else gh issue create --title "$title" --body "$body"; fi
  exit 0
fi

if [ -n "$sensitive" ]; then
  flag="**Security-sensitive files changed. Read these diffs before merging** (this app handles Claude credentials):

$(printf '%s\n' "$sensitive" | sed 's/^/- `/; s/$/`/')"
  title="[security review] merge upstream $short ($count commits)"
else
  flag="No security-sensitive files changed (checked: api, cache, claude_cli, instance_id, requirements, spec, build.py, .github)."
  title="merge upstream $short ($count commits)"
fi
body=$(printf '%s\n\nUpstream commits:\n\n```\n%s\n```\n\nBefore merging: skim upstream'"'"'s diff, run the tests, check the popup (UPSTREAM_SYNC.md sections 4 and 7).\n' "$flag" "$commits")

if ! run git push origin "$branch"; then
  # A GITHUB_TOKEN push is refused when the merge changes .github/workflows.
  msg="upstream sync $short: could not push the merge branch (usually because upstream changed .github/workflows). Merge by hand: git fetch upstream && git merge upstream/main on $THEME."
  if [ -n "$DRY" ]; then echo "[dry-run] issue: $msg"; else gh issue create --title "upstream sync $short: push refused" --body "$msg"; fi
  exit 0
fi
run gh pr create --base "$THEME" --head "$branch" --title "$title" --body "$body"
