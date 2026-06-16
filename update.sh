#!/usr/bin/env bash
set -e

# Pre-publish: validate local image references in Markdown files
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
bash "${SCRIPT_DIR}/scripts/check-images.sh"

git add -A
git commit -am "$(date "+%Y-%m-%d %H:%M:%S")"
git push