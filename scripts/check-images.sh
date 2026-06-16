#!/usr/bin/env bash
# check-images.sh — Validate that all local image references in Markdown files
# point to files that actually exist on disk.
#
# Usage:  bash scripts/check-images.sh
# Exit 0 if all references resolve; exit 1 and list missing files otherwise.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

missing=()
total_refs=0
total_files=0

while IFS= read -r mdfile; do
    md_dir="$(dirname "$mdfile")"
    total_files=$((total_files + 1))

    # Extract every ![alt](path) — capture the parenthesised portion.
    # grep -o returns only the matching text; sed strips the leading ![alt](
    # and trailing ) so we're left with the raw path (possibly with a title).
    while IFS= read -r raw; do
        # Strip everything from the first space onward (Markdown title text)
        img_path="${raw%% *}"

        # Skip absolute / protocol-relative URLs
        case "$img_path" in
            http://*|https://*|//*) continue ;;
        esac

        # Skip empty references
        [ -z "$img_path" ] && continue

        # Resolve relative to the Markdown file's own directory
        resolved="${md_dir}/${img_path}"

        total_refs=$((total_refs + 1))

        if [ ! -f "$resolved" ]; then
            # Portable relative path: strip REPO_ROOT prefix from absolute path
            rel="${mdfile#${REPO_ROOT}/}"
            missing+=("${rel}  ->  ${img_path}")
        fi
    done < <(grep -o '!\[[^]]*\]([^)]*)' "$mdfile" 2>/dev/null | sed 's/^!\[[^]]*\](//; s/)$//' || true)

done < <(find "$REPO_ROOT" \
    -path "$REPO_ROOT/.git"          -prune -o \
    -path "$REPO_ROOT/node_modules"  -prune -o \
    -path "$REPO_ROOT/_book"         -prune -o \
    -type f -name "*.md" -print | sort)

# ── Report ──────────────────────────────────────────────────────────────────

echo "Image reference check"
echo "  Markdown files scanned : ${total_files}"
echo "  Local image references : ${total_refs}"

if [ "${#missing[@]}" -gt 0 ]; then
    echo ""
    echo "ERROR: ${#missing[@]} missing image file(s):"
    echo ""
    for entry in "${missing[@]}"; do
        echo "  ✗  ${entry}"
    done
    echo ""
    echo "Fix: add the missing files or correct the paths in the Markdown sources."
    exit 1
else
    echo "  Missing                : 0"
    echo ""
    echo "All local image references resolve to existing files."
    exit 0
fi
