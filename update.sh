#!/usr/bin/env bash
set -euo pipefail

# Commit message: prefer $1, then $COMMIT_MESSAGE, fall back to timestamp
MSG="${1:-${COMMIT_MESSAGE:-$(date "+%Y-%m-%d %H:%M:%S")}}"

git add -A

# Exit cleanly when there are no staged changes
if git diff --cached --quiet; then
  echo "No changes to commit."
  exit 0
fi

git commit -m "$MSG"
git push