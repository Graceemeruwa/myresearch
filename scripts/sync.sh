#!/usr/bin/env bash
# Keep GitHub and the Earth Engine Code Editor in step. Nothing to edit.
#   ./scripts/sync.sh
set -uo pipefail

GEE_URL='https://earthengine.googlesource.com/users/forestwatchng/myresearch'
BRANCH='main'
GEE_REF='master'

cd "$(dirname "$0")/.."

git remote | grep -qx gee || git remote add gee "$GEE_URL"
[ "$(git remote get-url gee)" = "$GEE_URL" ] || git remote set-url gee "$GEE_URL"

echo "Code Editor to local"
if git fetch gee "$GEE_REF" 2>/dev/null; then
  if [ "$(git rev-list --count HEAD..FETCH_HEAD)" -gt 0 ]; then
    git merge --no-edit FETCH_HEAD || {
      echo "Conflict. Resolve, then: git add -A; git commit; ./scripts/sync.sh"
      exit 1
    }
  fi
else
  echo "  could not reach Earth Engine."
  echo "  Accept the repository once, and generate a password at"
  echo "  https://earthengine.googlesource.com/new-password"
  exit 1
fi

echo "GitHub to local";        git pull --no-edit origin "$BRANCH" || exit 1
echo "Local to GitHub";        git push origin "$BRANCH" || exit 1
echo "Local to Earth Engine";  git push gee "${BRANCH}:${GEE_REF}" || exit 1

echo "In step. Refresh the Code Editor."
git --no-pager log --oneline -5
