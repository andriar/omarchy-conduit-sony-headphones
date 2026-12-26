#!/usr/bin/env bash
# The layout rules of the Conduit design (FOUNDATION.md, "Layout") that a script can check:
# one popup width, and gaps, margins and paddings only on the 3 px scale.
#   scripts/layout-check.sh [file.qml ...]   (default: Panel.qml)
set -euo pipefail
cd "$(dirname "$0")/.."
files=("$@"); ((${#files[@]})) || files=(Panel.qml)
rc=0
while IFS=: read -r file line text; do
  # Word splitting is wanted: one line may hold several values.
  # shellcheck disable=SC2013
  for n in $(grep -oE 'Style\.space\([0-9]+\)' <<<"$text" | grep -oE '[0-9]+'); do
    case $n in 0 | 3 | 6 | 9 | 12 | 15 | 18 | 24) ;; *) echo "layout: $file:$line: $n px is not on the scale (3, 6, 9, 12, 15, 18, 24)" >&2; rc=1 ;; esac
  done
done < <(grep -HnE '^ *([a-z]+\.)?([a-zA-Z]*[Ss]pacing|[a-zA-Z]*[Mm]argins?|[a-zA-Z]*[Pp]adding|inset) *:' "${files[@]}" || true)
for f in "${files[@]}"; do
  if grep -q 'fittedContentWidth' "$f" && ! grep -q 'fittedContentWidth(Style.space(351))' "$f"; then
    echo "layout: $f: the popup width must be panel-width, Style.space(351)" >&2; rc=1
  fi
done
exit $rc
