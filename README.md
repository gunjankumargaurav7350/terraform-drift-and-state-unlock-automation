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

## Running Locally

```powershell
# Validate IaC and scripts without touching Azure state
./scripts/Detect-DriftAndNotify.ps1 -WorkingDir ./terraform -DryRun

# Simulate a state-unlock run
./scripts/Unlock-TerraformState.ps1 -WorkingDir ./terraform -LockId "00000000-0000-0000-0000-000000000000" -DryRun
```

### Module Layout

`terraform/` acts as the **Parent module**, wiring `map(object(...))` inputs via `for_each` to child modules under `terraform/modules/` (`resource_group`, `storage_account`).

## Design Docs
- [High-Level Design (HLD)](./docs/HLD.md) — design decisions, identity boundaries, and drift vs. unlock separation.
- [Low-Level Design (LLD)](./docs/LLD.md) — Terraform resources, script parameters, exit codes, and sequence flow.
