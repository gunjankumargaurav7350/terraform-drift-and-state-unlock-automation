# High-Level Design (HLD) — Terraform Drift Detection & State Unlock Automation

## 1. Objective & Scope
Continuously detect out-of-band infrastructure drift in Azure and automate safe diagnosis/release of stale Azure Blob Terraform state locks with real-time alerting.

## 2. Architecture & Flow Diagram
<p align="center">
  <img src="./architecture-pipeline-flow.svg" alt="Terraform Drift Detection & State Unlock Automation HLD &amp; Pipeline Flow" width="100%" />
</p>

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

## 3. Actors & System Components
- **Platform / DevOps Engineer**
- **GitHub Actions / Azure DevOps Runner**
- **Azure Storage Remote State (Blob Lease)**
- **Microsoft Teams & SMTP Mail Relay**

## 4. Security, Identity & Trust Boundaries
- Runner authenticates to Azure via Workload Identity / Managed Identity (`use_azuread_auth = true`, `shared_access_key_enabled = false`).
- Drift check is strictly read-only (`terraform plan -detailed-exitcode`); no auto-apply is executed without review.
- State unlock (`az storage blob lease break` / `terraform force-unlock`) requires explicit manual `workflow_dispatch` or Azure DevOps approval gate.

## 5. CI/CD Pipeline Design
```mermaid
flowchart LR
    S1["Trigger: Push / PR / Cron 06:00 UTC / Dispatch"] --> S2["Stage 1: Validate (bash -n, fmt -check, validate)"]
    S2 --> S3{"workflow_dispatch?"}
    S3 -- "drift-check" --> S4["Stage 2A: Detect-DriftAndNotify.ps1"]
    S3 -- "unlock-state" --> S5["Stage 2B: Unlock-TerraformState.ps1 (Approval Gate)"]
    S4 --> S6["Stage 3: Teams & SMTP Notification"]
    S5 --> S6
```

## 6. Non-Functional Requirements & Reliability
- **Idempotency:** All Terraform modules and dry-run/validation scripts can be re-executed safely without side effects.
- **Auditability:** Every CI/CD execution logs exit codes, diff summaries, and policy checks in GitHub Actions (`.github/workflows/drift-and-unlock.yml`) and Azure DevOps (`azure-pipelines.yml`).
- **Portability:** Validated across Linux CI runners (`ubuntu-latest`) and Windows workstations (`PowerShell` + `Git Bash`).
