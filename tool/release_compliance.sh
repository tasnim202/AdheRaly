#!/usr/bin/env bash
set -u

PROJECT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PIN="ca9c70a5c6e80cd07d187561f7f61acdc7764e83"
REPO_URL="https://github.com/mjmirza/app-store-compliance.git"
CACHE_BASE="${XDG_CACHE_HOME:-$HOME/.cache}/adhera"
PLAYBOOK="$CACHE_BASE/app-store-compliance"

if [ ! -f "$PROJECT/pubspec.yaml" ]; then
  echo "ERROR: Flutter project not found at $PROJECT" >&2
  exit 2
fi

for helper in \
  "$PROJECT/tool/adhera_release_preflight.py" \
  "$PROJECT/tool/adhera_waiver_check.py"
do
  if [ ! -f "$helper" ]; then
    echo "ERROR: required helper missing: $helper" >&2
    exit 2
  fi
done

mkdir -p "$CACHE_BASE"

if [ ! -d "$PLAYBOOK/.git" ]; then
  echo "Installing pinned App Store Compliance playbook..."
  git clone -q "$REPO_URL" "$PLAYBOOK" || exit 3
fi

cd "$PLAYBOOK" || exit 3
if ! git cat-file -e "$PIN^{commit}" 2>/dev/null; then
  git fetch -q origin "$PIN" || exit 3
fi
git checkout -q --detach "$PIN" || exit 3
cd "$PROJECT" || exit 2

printf '\n============================================================\n'
printf '  AdheRaly release compliance check\n'
printf '============================================================\n\n'

python3 "$PROJECT/tool/adhera_release_preflight.py" "$PROJECT"
PREFLIGHT_STATUS=$?

printf '\n-- Upstream Apple / Google rejection guard -----------------\n'
GUARD_LOG="$(mktemp)"

bash "$PLAYBOOK/agent-os/hooks/app-store-compliance-guard.sh" "$PROJECT" 2>&1 | tee "$GUARD_LOG"
RAW_STATUS=${PIPESTATUS[0]}

VALIDATED_STATUS=$RAW_STATUS
WAIVED=0
UNWAIVED=0

CRITICAL_IDS="$(
  grep -E '^[[:space:]]*\[CRITICAL\][[:space:]]+[A-Z0-9]+(-[A-Z0-9._]+)+[[:space:]]+' "$GUARD_LOG" \
  | sed -E 's/^[[:space:]]*\[CRITICAL\][[:space:]]+([A-Z0-9]+(-[A-Z0-9._]+)+).*/\1/' \
  | sort -u
)"

if [ "$RAW_STATUS" -ne 0 ] && [ -n "$CRITICAL_IDS" ]; then
  printf '\n-- AdheRaly validated waivers -------------------------------\n'

  while IFS= read -r finding_id; do
    [ -z "$finding_id" ] && continue
    TMP="$(mktemp)"

    if python3 "$PROJECT/tool/adhera_waiver_check.py" "$PROJECT" "$finding_id" >"$TMP" 2>&1; then
      printf '  [WAIVED] %s\n' "$finding_id"
      sed 's/^/           /' "$TMP"
      WAIVED=$((WAIVED + 1))
    else
      printf '  [NOT WAIVED] %s\n' "$finding_id"
      sed 's/^/               /' "$TMP"
      UNWAIVED=$((UNWAIVED + 1))
    fi

    rm -f "$TMP"
  done <<< "$CRITICAL_IDS"

  if [ "$UNWAIVED" -eq 0 ] && [ "$WAIVED" -gt 0 ]; then
    VALIDATED_STATUS=0
    printf '\nAll Critical findings in this run were covered by validated, narrow AdheRaly waivers.\n'
  fi
fi

rm -f "$GUARD_LOG"

printf '\nPinned playbook revision: %s\n' "$PIN"
printf 'AdheRaly preflight exit: %s | upstream raw exit: %s | validated upstream exit: %s\n' \
  "$PREFLIGHT_STATUS" "$RAW_STATUS" "$VALIDATED_STATUS"

if [ "$PREFLIGHT_STATUS" -ne 0 ] || [ "$VALIDATED_STATUS" -ne 0 ]; then
  printf '\nRESULT: NOT CLEAR FOR STORE SUBMISSION. Fix unwaived code blockers above and rerun.\n'
  exit 1
fi

printf '\nRESULT: No unwaived code-detectable critical blocker found.\n'
printf 'High/Medium findings and manual App Store Connect / Play Console requirements still need review.\n'
exit 0
