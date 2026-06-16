#!/usr/bin/env bash
# check-links.sh — extract HTTP/HTTPS links from README files and probe them.
# Exit non-zero if any link is unreachable.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ALLOWLIST_FILE="$REPO_ROOT/.github/link-allowlist.txt"

FILES=(
  "$REPO_ROOT/README.md"
  "$REPO_ROOT/v1.0/README.md"
)

TIMEOUT=15
MAX_RETRIES=2
FAILED=0
CHECKED=0

# ---------- load allowlist ----------
declare -a ALLOWLIST=()
if [[ -f "$ALLOWLIST_FILE" ]]; then
  while IFS= read -r line; do
    line="${line%%#*}"          # strip comments
    line="${line// /}"          # strip spaces
    [[ -z "$line" ]] && continue
    ALLOWLIST+=("$line")
  done < "$ALLOWLIST_FILE"
fi

is_allowed() {
  local url="$1"
  for domain in "${ALLOWLIST[@]}"; do
    if [[ "$url" == *"$domain"* ]]; then
      return 0
    fi
  done
  return 1
}

# ---------- extract unique URLs ----------
collect_urls() {
  for f in "${FILES[@]}"; do
    if [[ -f "$f" ]]; then
      grep -oE 'https?://[^)"> ]+' "$f"
    fi
  done | sort -u
}

# ---------- probe a single URL ----------
probe_url() {
  local url="$1"
  local attempt
  for (( attempt=1; attempt<=MAX_RETRIES; attempt++ )); do
    # Try HEAD first (lighter)
    status=$(curl -o /dev/null -s -w '%{http_code}' \
      --head -L --max-time "$TIMEOUT" \
      -A "Mozilla/5.0 (GitHub-Actions-Link-Checker)" \
      "$url" 2>/dev/null || true)

    # Some servers reject HEAD; fall back to GET
    if [[ "$status" == "000" || "$status" == "405" ]]; then
      status=$(curl -o /dev/null -s -w '%{http_code}' \
        -L --max-time "$TIMEOUT" \
        -A "Mozilla/5.0 (GitHub-Actions-Link-Checker)" \
        "$url" 2>/dev/null || true)
    fi

    # 2xx / 3xx → success
    if [[ "$status" =~ ^[23] ]]; then
      return 0
    fi

    # retry after short pause for transient errors
    if (( attempt < MAX_RETRIES )); then
      sleep 2
    fi
  done

  # still failing after retries
  echo "$status $url"
  return 1
}

# ---------- main ----------
mapfile -t URLS < <(collect_urls)

if [[ ${#URLS[@]} -eq 0 ]]; then
  echo "No URLs found in target files."
  exit 0
fi

echo "Found ${#URLS[@]} unique URL(s) to check."

declare -a FAILURES=()

for url in "${URLS[@]}"; do
  if is_allowed "$url"; then
    echo "SKIP  $url (allowlisted)"
    continue
  fi

  CHECKED=$((CHECKED + 1))
  if result=$(probe_url "$url"); then
    echo "  OK  $url"
  else
    echo "FAIL  $result"
    FAILURES+=("$result")
    FAILED=$((FAILED + 1))
  fi
done

# ---------- job summary ----------
summary_file="${GITHUB_STEP_SUMMARY:-/dev/null}"
{
  echo "## Link Check Results"
  echo ""
  echo "Checked **$CHECKED** link(s) across ${#FILES[@]} file(s)."
  echo ""
  if (( FAILED > 0 )); then
    echo ":x: **$FAILED** broken link(s) found:"
    echo ""
    echo "| Status | URL |"
    echo "|--------|-----|"
    for entry in "${FAILURES[@]}"; do
      code="${entry%% *}"
      link="${entry#* }"
      echo "| \`$code\` | $link |"
    done
  else
    echo ":white_check_mark: All links are reachable."
  fi
} >> "$summary_file"

if (( FAILED > 0 )); then
  echo ""
  echo "::error::$FAILED broken link(s) detected. See job summary for details."
  exit 1
fi

echo ""
echo "All $CHECKED link(s) OK."
