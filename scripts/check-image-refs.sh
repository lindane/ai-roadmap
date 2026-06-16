#!/usr/bin/env bash
# check-image-refs.sh — Validate that every local image referenced in Markdown
# files actually exists on disk.  Exits 0 when all references resolve, exits 1
# and prints the missing paths when any are broken.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ERRORS=$(mktemp)
trap 'rm -f "$ERRORS"' EXIT

checked=0

while IFS= read -r mdfile; do
  dir="$(dirname "$mdfile")"
  lineno=0

  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))

    # Collect image paths from ![alt](path)
    paths=()
    while IFS= read -r match; do
      [ -z "$match" ] && continue
      p="$(echo "$match" | sed 's/.*](\([^)]*\))/\1/' | sed 's/[?#].*//' | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')"
      paths+=("$p")
    done < <(echo "$line" | grep -oE '!\[[^]]*\]\([^)]+\)' || true)

    # Collect image paths from <img src="...">
    while IFS= read -r match; do
      [ -z "$match" ] && continue
      p="$(echo "$match" | sed "s/.*src=[\"']\([^\"']*\)[\"'].*/\1/" | sed 's/[?#].*//' | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')"
      paths+=("$p")
    done < <(echo "$line" | grep -oiE '<img[^>]+src=[\"'"'"'][^\"'"'"']+[\"'"'"']' || true)

    for path in "${paths[@]+"${paths[@]}"}"; do
      # Skip URLs and empty paths
      case "$path" in
        http://*|https://*|"") continue ;;
      esac

      resolved="$dir/$path"
      checked=$((checked + 1))
      if [ ! -f "$resolved" ]; then
        echo "MISSING: $mdfile:$lineno -> $path" | tee -a "$ERRORS"
      fi
    done
  done < "$mdfile"
done < <(find "$REPO_ROOT" -name '*.md' -not -path '*/.git/*' -not -path '*/node_modules/*' | sort)

if [ -s "$ERRORS" ]; then
  count=$(wc -l < "$ERRORS" | tr -d ' ')
  echo ""
  echo "ERROR: $count broken image reference(s) found."
  exit 1
fi

echo "OK: All local image references resolved ($checked checked)."
exit 0
