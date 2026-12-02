#!/usr/bin/env bash
# Mirror this repository into the Earth Engine Code Editor.
#
#   first run:  ./scripts/sync-to-gee.sh <gee-user> <gee-repo>
#   afterwards: ./scripts/sync-to-gee.sh
#
# Earth Engine's Code Editor reads the master branch, so main is pushed to
# master there. Set GEE_BRANCH to override.
set -euo pipefail

cd "$(dirname "$0")/.."
LOCAL_BRANCH="${LOCAL_BRANCH:-main}"
GEE_BRANCH="${GEE_BRANCH:-master}"

if ! git remote | grep -qx gee; then
  user="${1:-}"; repo="${2:-}"
  if [ -z "$user" ] || [ -z "$repo" ]; then
    echo "First run. Create the repository in the Code Editor (Scripts panel, +,"
    echo "Repository), generate a git password at"
    echo "https://earthengine.googlesource.com/new-password, then rerun as:"
    echo "  $0 <gee-user> <gee-repo>"
    exit 1
  fi
  git remote add gee "https://earthengine.googlesource.com/users/$user/$repo"
  echo "remote 'gee' added"
fi

git pull --ff-only origin "$LOCAL_BRANCH"
git push gee "${LOCAL_BRANCH}:${GEE_BRANCH}"
echo "Done. Refresh the Code Editor."
git --no-pager log --oneline -3
