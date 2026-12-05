# High-Level Design — Terraform Drift Detection & State Unlock

## Problem Statement
Out-of-band console edits cause configuration drift, while interrupted CI/CD jobs leave active leases on Azure Blob remote state files. Teams need automated visibility into drift without risking unintended `apply` runs, and a controlled recovery path for stuck locks.

## Architecture Overview
![Architecture & Pipeline Flow](./architecture-pipeline-flow.svg)

```mermaid
flowchart LR
    CRON["Nightly Schedule (06:00 UTC)"] --> RUNNER["CI Runner (AzDO / GitHub)"]
    MAN["Operator Dispatch (Lock UUID)"] --> RUNNER
    RUNNER -->|Entra ID / OIDC| BLOB["Azure Storage Remote State"]
    RUNNER -->|Exit Code 2| DIFF["Diff Extractor"]
    DIFF --> TEAMS["Microsoft Teams Webhook"]
    DIFF --> SMTP["SMTP HTML Email"]
```

## Key Design Decisions & Trade-offs
1. **Entra ID Auth over Storage Keys (`use_azuread_auth = true`):** The reference `azurerm_storage_account` sets `shared_access_key_enabled = false`. Storage keys grant full account bypass; Entra ID RBAC scopes CI runners strictly to Blob Data Contributor on the state container.
2. **Read-Only Drift Checks:** `Detect-DriftAndNotify.ps1` runs `terraform plan -detailed-exitcode` only. Auto-remediation (`apply`) is intentionally excluded so unexpected portal hotfixes are reviewed before being overwritten.
3. **Explicit Lease Break Gate:** Breaking an Azure Blob lease (`az storage blob lease break`) is only reachable via manual `workflow_dispatch` with `action=unlock-state`, preventing a scheduled job from breaking an active deployment lock.

## Failure & Recovery Behavior
- **Exit `0`:** State matches configuration; workflow exits cleanly.
- **Exit `2`:** Drift detected; diff lines matching `Plan:|will be|must be replaced` are sent to Teams and SMTP, and the pipeline surfaces the alert.
- **Missing Webhooks / SMTP:** When notification env vars are absent, scripts log an informational message and avoid crashing local dry-runs.
