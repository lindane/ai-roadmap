#!/usr/bin/env bash
set -euo pipefail

git add -A

if git diff --cached --quiet; then
  echo "No changes to commit."
  exit 0
fi

msg="${1:-${COMMIT_MSG:-$(date "+%Y-%m-%d %H:%M:%S")}}"

git commit -m "$msg"
git push
