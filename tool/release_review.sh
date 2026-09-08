#!/usr/bin/env bash
set -u

PROJECT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

"$PROJECT/tool/release_compliance.sh" "$PROJECT" --quick
GATE_STATUS=$?

printf '\n============================================================\n'
printf '  AdheRa reviewed High / Medium findings\n'
printf '============================================================\n\n'
python3 "$PROJECT/tool/adhera_release_triage.py" "$PROJECT"
TRIAGE_STATUS=$?

printf '\n============================================================\n'
printf '  AdheRa iOS privacy dependency audit\n'
printf '============================================================\n\n'
python3 "$PROJECT/tool/ios_privacy_dependency_audit.py" "$PROJECT"
PRIVACY_STATUS=$?

printf '\nCode gate exit: %s | triage exit: %s | iOS privacy dependency exit: %s\n' \
  "$GATE_STATUS" "$TRIAGE_STATUS" "$PRIVACY_STATUS"

if [ "$GATE_STATUS" -ne 0 ]; then
  exit "$GATE_STATUS"
fi
if [ "$PRIVACY_STATUS" -ne 0 ]; then
  exit "$PRIVACY_STATUS"
fi
exit "$TRIAGE_STATUS"
