# Low-Level Design (LLD) — Terraform Drift Detection & State Unlock Automation

## 1. Component & File Inventory
| File / Module | Responsibility & Implementation Details |
| :--- | :--- |
| `terraform/main.tf` | Provisions `azurerm_resource_group`, hardened `azurerm_storage_account` (TLS 1.2+, private access, versioning, 30d retention, `shared_access_key_enabled = false`), and private `tfstate` container. |
| `scripts/Detect-DriftAndNotify.ps1` | Runs `terraform plan -detailed-exitcode`, captures exit code `0/2/1`, extracts `Plan:` / resource diff lines, and dispatches Teams Adaptive Card + SMTP HTML email. |
| `scripts/Unlock-TerraformState.ps1` | Inspects `properties.lease.status` via `az storage blob show`, breaks locked leases when `-BreakBlobLease` is specified, runs `terraform force-unlock -force`, and posts Teams audit alert. |
| `scripts/drift-and-unlock.sh` | POSIX Bash wrapper supporting `validate`, `drift`, and `unlock` modes for Linux runners. |
| `.github/workflows/drift-and-unlock.yml` | PR/push validation + daily `0 6 * * *` cron + `workflow_dispatch` (`action`: `validate`, `drift-check`, `unlock-state`, `lock_id`). |
| `azure-pipelines.yml` | Multi-stage Azure DevOps YAML with `Validate` and `DriftCheck` stages + nightly schedule. |

## 2. Detailed Execution Sequence (LLD)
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

## 3. Pipeline Stage Specification
| Stage | Tooling / Script | Failure / Gate Behavior |
| :--- | :--- | :--- |
| Stage 1 | Checkout & Setup TF 1.14.7 | Fails build immediately on non-zero exit code |
| Stage 2 | Bash & PS1 Lint | Fails build immediately on non-zero exit code |
| Stage 3 | TF fmt -check & validate | Fails build immediately on non-zero exit code |
| Stage 4 | Dry-Run / Drift Exit Check | Fails build immediately on non-zero exit code |
| Stage 5 | Teams & Email Alert | Fails build immediately on non-zero exit code |

## 4. Error Handling & Exit Codes
- `0` — Validation / policy check / execution succeeded cleanly.
- `1` — Configuration syntax error, missing required inputs, or policy threshold breach.
- `2` — Drift or operational alert condition detected (where applicable, e.g., `terraform plan -detailed-exitcode` or failed job audit).

## 5. Dual CI/CD Implementation Files
- **GitHub Actions:** `.github/workflows/drift-and-unlock.yml`
- **Azure DevOps Pipelines:** `azure-pipelines.yml`
