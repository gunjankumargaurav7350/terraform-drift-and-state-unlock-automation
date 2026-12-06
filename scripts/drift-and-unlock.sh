#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-drift}"
TF_DIR="${2:-./terraform}"
LOCK_ID="${3:-}"

if [[ "$ACTION" == "validate" ]]; then
  terraform -chdir="$TF_DIR" fmt -check -recursive
  terraform -chdir="$TF_DIR" init -backend=false
  terraform -chdir="$TF_DIR" validate
  echo "[OK] Terraform validation complete."
elif [[ "$ACTION" == "drift" ]]; then
  set +e
  terraform -chdir="$TF_DIR" plan -detailed-exitcode -input=false -no-color > /tmp/drift-plan.txt 2>&1
  CODE=$?
  set -e
  if [[ "$CODE" -eq 0 ]]; then
    echo "[OK] No drift detected."
  elif [[ "$CODE" -eq 2 ]]; then
    echo "[ALERT] Drift detected!"
    grep -E "Plan:|will be|must be replaced" /tmp/drift-plan.txt || true
    exit 2
  else
    cat /tmp/drift-plan.txt
    exit "$CODE"
  fi
elif [[ "$ACTION" == "unlock" ]]; then
  if [[ -z "$LOCK_ID" ]]; then
    echo "Usage: $0 unlock <tf_dir> <lock_id>" >&2
    exit 1
  fi
  terraform -chdir="$TF_DIR" force-unlock -force "$LOCK_ID"
else
  echo "Unknown action: $ACTION" >&2
  exit 1
fi
