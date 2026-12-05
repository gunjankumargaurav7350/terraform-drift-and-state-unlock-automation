# Terraform Drift Detection & State Unlock Automation

Automated **Terraform Drift Detection**, **Azure Blob Remote State Lease / Lock Inspection**, **Safe State Unlock**, and **Multi-Channel Alerting (Email SMTP + Microsoft Teams)** for GitHub Actions and Azure DevOps.

## Architecture

```
[ Scheduled Cron / Manual Dispatch ]
                 |
                 v
[ 1. Check Remote State Lease (Azure Blob) ]
   |-- Locked & Stale? --> [ Optional Safe Unlock + Audit Alert ]
   |-- Unlocked        --> [ Run terraform plan -detailed-exitcode ]
                                 |
          +----------------------+----------------------+
          | (Exit 0: No Drift)   | (Exit 2: Drift!)     | (Exit 1: Error)
          v                      v                      v
   [ Pass & Log ]     [ Parse +/-/~ Changes ]   [ Notify Failure ]
                                 |
                                 v
                  [ Send Email (SMTP) + Teams Card ]
```

## Features
- **Drift Detection:** Uses `terraform plan -detailed-exitcode` (`0` = clean, `2` = drift detected, `1` = error).
- **State Unlock Automation:** Inspects Azure Storage Blob lease state (`az storage blob show`), breaks stale blob leases or runs `terraform force-unlock`, and sends an audit notification.
- **Notifications:** Rich HTML Email (SMTP) + Microsoft Teams Webhook adaptive alert payload.
- **Dual CI/CD:** Ready-to-run GitHub Actions (`.github/workflows/drift-and-unlock.yml`) and Azure DevOps YAML (`azure-pipelines.yml`).

## Quick Start
```powershell
# Run drift detection locally (dry-run)
./scripts/Detect-DriftAndNotify.ps1 -WorkingDir ./terraform -DryRun

# Inspect or unlock a stuck state lock
./scripts/Unlock-TerraformState.ps1 -WorkingDir ./terraform -LockId "<LOCK-UUID>" -DryRun
```
