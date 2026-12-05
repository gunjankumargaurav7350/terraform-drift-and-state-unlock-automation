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

---

## Architecture Documentation (HLD, LLD & Pipeline Design)

> Full specifications: [**High-Level Design (HLD)**](./docs/HLD.md) · [**Low-Level Design (LLD)**](./docs/LLD.md)

<p align="center">
  <img src="./docs/architecture-pipeline-flow.svg" alt="Terraform Drift Detection & State Unlock Automation Architecture &amp; Pipeline Flow" width="100%" />
</p>

### High-Level Design (HLD)
Continuously detect out-of-band infrastructure drift in Azure and automate safe diagnosis/release of stale Azure Blob Terraform state locks with real-time alerting.

```mermaid
flowchart LR
    T["Scheduled Cron / Manual Trigger"] --> L{"Blob State Locked?"}
    L -- "Yes (Stale Lock)" --> U["Break Azure Blob Lease / force-unlock"]
    U --> N["Send Unlock Audit Alert"]
    L -- "No (Unlocked)" --> P["Run terraform plan -detailed-exitcode"]
    P -- "Exit 0" --> OK["No Drift - Pipeline Green"]
    P -- "Exit 2" --> D["Parse +/-/~ Resource Changes"]
    D --> A["Dispatch HTML Email + Teams Card"]
    P -- "Exit 1" --> E["Alert Pipeline Failure"]
```

### CI/CD Pipeline Design
```mermaid
flowchart LR
    S1["Trigger: Push / PR / Cron 06:00 UTC / Dispatch"] --> S2["Stage 1: Validate (bash -n, fmt -check, validate)"]
    S2 --> S3{"workflow_dispatch?"}
    S3 -- "drift-check" --> S4["Stage 2A: Detect-DriftAndNotify.ps1"]
    S3 -- "unlock-state" --> S5["Stage 2B: Unlock-TerraformState.ps1 (Approval Gate)"]
    S4 --> S6["Stage 3: Teams & SMTP Notification"]
    S5 --> S6
```

### Low-Level Design (LLD)
| Component / File | Technical Responsibility |
| :--- | :--- |
| `terraform/main.tf` | Provisions `azurerm_resource_group`, hardened `azurerm_storage_account` (TLS 1.2+, private access, versioning, 30d retention, `shared_access_key_enabled = false`), and private `tfstate` container. |
| `scripts/Detect-DriftAndNotify.ps1` | Runs `terraform plan -detailed-exitcode`, captures exit code `0/2/1`, extracts `Plan:` / resource diff lines, and dispatches Teams Adaptive Card + SMTP HTML email. |
| `scripts/Unlock-TerraformState.ps1` | Inspects `properties.lease.status` via `az storage blob show`, breaks locked leases when `-BreakBlobLease` is specified, runs `terraform force-unlock -force`, and posts Teams audit alert. |
| `scripts/drift-and-unlock.sh` | POSIX Bash wrapper supporting `validate`, `drift`, and `unlock` modes for Linux runners. |
| `.github/workflows/drift-and-unlock.yml` | PR/push validation + daily `0 6 * * *` cron + `workflow_dispatch` (`action`: `validate`, `drift-check`, `unlock-state`, `lock_id`). |
| `azure-pipelines.yml` | Multi-stage Azure DevOps YAML with `Validate` and `DriftCheck` stages + nightly schedule. |

```mermaid
sequenceDiagram
    autonumber
    participant CI as GitHub Actions / AzDO
    participant PS as Detect-DriftAndNotify.ps1
    participant AZ as Azure Blob Remote State
    participant TF as Terraform CLI
    participant NT as SMTP / Teams Webhook
    CI->>PS: Invoke with WorkingDir & Webhook/SMTP env
    PS->>TF: terraform plan -detailed-exitcode -no-color
    TF->>AZ: Acquire temporary state lease & refresh state
    AZ-->>TF: Current Azure resource state
    TF-->>PS: Exit code (0=Clean, 2=Drift, 1=Error)
    alt Drift Detected (Exit 2)
        PS->>PS: Filter lines matching Plan/will be/replaced
        PS->>NT: POST MessageCard + Send HTML MailMessage
    else Stale Lock Remediation
        CI->>AZ: az storage blob show (lease.status == locked)
        CI->>AZ: az storage blob lease break + force-unlock
        CI->>NT: Send State Unlock Audit Notification
    end
```
