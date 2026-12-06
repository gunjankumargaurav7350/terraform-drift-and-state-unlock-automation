# Terraform Drift Detection & State Unlock

Daily drift detection and safe Azure Blob state lock recovery for Terraform stacks running on **GitHub Actions** and **Azure DevOps**.

Most Terraform pipelines break in two predictable ways: someone modifies an NSG or storage setting directly in the Azure Portal (drift), or a cancelled pipeline leaves an orphaned lease on the `.tfstate` blob. This repo separates **read-only drift checks** from **gated lock release** so neither requires manual portal clicking.

## Repository Layout

```text
.
├── .github/workflows/drift-and-unlock.yml
├── azure-pipelines.yml
├── docs/
│   ├── HLD.md
│   ├── LLD.md
│   └── architecture-pipeline-flow.svg
├── scripts/
│   ├── Detect-DriftAndNotify.ps1
│   ├── Unlock-TerraformState.ps1
│   └── drift-and-unlock.sh
└── terraform/
    ├── modules/              # Child modules (called via for_each + map)
    │   ├── resource_group/
    │   └── storage_account/
    ├── backend.hcl.example
    ├── main.tf
    ├── outputs.tf
    ├── terraform.tfvars.example
    ├── variables.tf
    └── versions.tf
```

## Flow & Pipeline Design

![Architecture & Pipeline Flow](./docs/architecture-pipeline-flow.svg)

```mermaid
flowchart LR
    T["Cron 06:00 UTC / Manual Dispatch"] --> L{"Blob Lease Locked?"}
    L -- "Yes (Manual Unlock)" --> U["az storage blob lease break + force-unlock"]
    U --> N["Teams Audit Card"]
    L -- "No" --> P["terraform plan -detailed-exitcode"]
    P -- "0" --> OK["Clean (No Drift)"]
    P -- "2" --> D["Extract Diff Lines"] --> AL["Teams Card + HTML Email"]
    P -- "1" --> ERR["Alert Plan Error"]
```

## Prerequisites & Environment Variables

| Variable | Used By | Purpose |
| :--- | :--- | :--- |
| `TEAMS_WEBHOOK_URL` | Both PowerShell scripts | Incoming Microsoft Teams webhook URL |
| `SMTP_SERVER`, `SMTP_USER`, `SMTP_PASSWORD` | `Detect-DriftAndNotify.ps1` | Authenticated SMTP relay (port 587 SSL) |
| `NOTIFY_EMAIL_TO` | `Detect-DriftAndNotify.ps1` | Recipient distribution list |
| `TF_STATE_STORAGE_ACCOUNT`, `TF_STATE_BLOB_NAME` | `Unlock-TerraformState.ps1` | Target state blob when breaking an Azure lease |

## Step-by-Step Execution Guide

### Prerequisites
- **Terraform** `>= 1.6.0`
- **Azure CLI** (`az`) logged into your target tenant/subscription
- **PowerShell** `7+` / `5.1` (or **Bash** `4+` on Linux/macOS)

### Execution Steps

1. **Clone the repository**
   ```bash
   git clone https://github.com/gunjankumargaurav7350/terraform-drift-and-state-unlock-automation.git
   cd terraform-drift-and-state-unlock-automation
   ```

2. **Authenticate with Azure CLI**
   ```bash
   az login
   az account show
   az account set --subscription "<SUBSCRIPTION_ID>"
   ```

3. **Configure backend and Parent `map(object)` variables**
   ```powershell
   Copy-Item terraform/backend.hcl.example terraform/backend.hcl
   Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
   ```
   Edit `terraform/backend.hcl` (your Azure Storage state container/key) and `terraform/terraform.tfvars` (`resource_groups` and `storage_accounts` maps consumed via `for_each`).

4. **Format and validate Parent + Child modules offline**
   ```bash
   terraform -chdir=terraform fmt -check -recursive
   terraform -chdir=terraform init -backend=false
   terraform -chdir=terraform validate
   ```

5. **Test drift detection and state-unlock scripts in Dry-Run mode**
   ```powershell
   ./scripts/Detect-DriftAndNotify.ps1 -WorkingDir ./terraform -DryRun
   ./scripts/Unlock-TerraformState.ps1 -WorkingDir ./terraform -LockId "00000000-0000-0000-0000-000000000000" -DryRun
   ```
   *(Linux/macOS syntax check: `bash -n scripts/drift-and-unlock.sh`)*

6. **Initialize remote backend and deploy baseline infrastructure**
   ```bash
   terraform -chdir=terraform init -backend-config=backend.hcl
   terraform -chdir=terraform plan -out=tfplan
   terraform -chdir=terraform apply tfplan
   ```

7. **Run Live drift detection & emergency state unlock**
   ```powershell
   $env:TEAMS_WEBHOOK_URL         = "https://outlook.office.com/webhook/..."
   $env:SMTP_SERVER               = "smtp.office365.com"
   $env:SMTP_USER                 = "alerts@company.com"
   $env:SMTP_PASSWORD             = "<smtp-password>"
   $env:NOTIFY_EMAIL_TO           = "platform-ops@company.com"
   ./scripts/Detect-DriftAndNotify.ps1 -WorkingDir ./terraform
   ```
   If a cancelled pipeline leaves an orphaned state lock:
   ```powershell
   $env:TF_STATE_STORAGE_ACCOUNT  = "<state-storage-account>"
   $env:TF_STATE_BLOB_NAME        = "drift-demo.tfstate"
   ./scripts/Unlock-TerraformState.ps1 -WorkingDir ./terraform -LockId "<LOCK_GUID>" -BreakBlobLease
   ```

8. **Run in CI/CD**
   - [.github/workflows/drift-and-unlock.yml](./.github/workflows/drift-and-unlock.yml) (scheduled daily `06:00 UTC` + manual `workflow_dispatch`)
   - [azure-pipelines.yml](./azure-pipelines.yml)

9. **Teardown (when finished)**
   ```bash
   terraform -chdir=terraform destroy
   ```

### Module Layout

`terraform/` acts as the **Parent module**, wiring `map(object(...))` inputs via `for_each` to child modules under `terraform/modules/` (`resource_group`, `storage_account`).

## Design Docs
- [High-Level Design (HLD)](./docs/HLD.md) — design decisions, identity boundaries, and drift vs. unlock separation.
- [Low-Level Design (LLD)](./docs/LLD.md) — Terraform resources, script parameters, exit codes, and sequence flow.
