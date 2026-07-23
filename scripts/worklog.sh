#!/usr/bin/env bash
# worklog.sh — append a timestamped bullet to today's worklog file.
#
# Usage:
#   scripts/worklog.sh "Short description of what was done (with a link if useful)"
#
# Creates worklog/<Chicago-date>.md from worklog/TEMPLATE.md on first use of the day,
# then appends "- HH:MM  <message>" under the file. Read by the nightly work-summary job.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKLOG_DIR="$REPO_ROOT/worklog"

if [ "$#" -lt 1 ] || [ -z "${1:-}" ]; then
  echo "usage: scripts/worklog.sh \"what you worked on\"" >&2
  exit 2
fi
MESSAGE="$*"

# Chicago calendar day + local time-of-day for the bullet.
DAY="$(TZ=America/Chicago date +%Y-%m-%d)"
STAMP="$(TZ=America/Chicago date +%H:%M)"
FILE="$WORKLOG_DIR/$DAY.md"

mkdir -p "$WORKLOG_DIR"
if [ ! -f "$FILE" ]; then
  if [ -f "$WORKLOG_DIR/TEMPLATE.md" ]; then
    sed "s/YYYY-MM-DD/$DAY/" "$WORKLOG_DIR/TEMPLATE.md" > "$FILE"
  else
    printf '# %s — Worklog\n\n' "$DAY" > "$FILE"
  fi
fi

printf -- '- %s  %s\n' "$STAMP" "$MESSAGE" >> "$FILE"
echo "Logged to worklog/$DAY.md: $STAMP  $MESSAGE"
