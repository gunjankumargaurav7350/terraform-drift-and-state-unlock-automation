# Low-Level Design — Terraform Drift Detection & State Unlock

## Terraform Stack (`terraform/`)
| File | Key Resources / Settings |
| :--- | :--- |
| `versions.tf` | `required_version >= 1.6.0, < 2.0.0`, `hashicorp/azurerm ~> 4.0`, `prevent_deletion_if_contains_resources = true` |
| `main.tf` | `azurerm_resource_group.this`, `azurerm_storage_account.state` (GRS, TLS 1.2, `public_network_access_enabled = false`, 30d blob & container soft-delete, `shared_access_key_enabled = false`), `azurerm_storage_container.tfstate` |
| `variables.tf` | `location` (`centralindia`), `environment` (`prod`), `resource_group_name`, `storage_account_name`, `owner` |
| `backend.hcl.example` | Sample `azurerm` backend configuration using `use_azuread_auth = true` |

## Script Specifications

### `scripts/Detect-DriftAndNotify.ps1`
- **Parameters:** `-WorkingDir`, `-TeamsWebhookUrl`, `-SmtpServer`, `-SmtpPort` (587), `-SmtpUser`, `-SmtpPassword`, `-NotifyEmailTo`, `-DryRun`.
- **DryRun Path:** Runs `terraform fmt -check`, `terraform init -backend=false`, and `terraform validate`.
- **Live Path:** Executes `terraform plan -detailed-exitcode -input=false -no-color`.

### `scripts/Unlock-TerraformState.ps1`
- **Parameters:** `-WorkingDir`, `-LockId`, `-StorageAccountName`, `-ContainerName` (`tfstate`), `-BlobName`, `-TeamsWebhookUrl`, `-BreakBlobLease`, `-DryRun`.
- **Lease Check:** Queries `az storage blob show --query "properties.lease.status" -o tsv`; invokes `az storage blob lease break` only when status equals `locked`.

## Execution Sequence
```mermaid
sequenceDiagram
    autonumber
    participant CI as GitHub Actions / AzDO
    participant PS as PowerShell Script
    participant TF as Terraform CLI
    participant AZ as Azure Blob Storage
    participant NT as Teams / SMTP
    CI->>PS: Run Detect-DriftAndNotify.ps1
    PS->>TF: terraform plan -detailed-exitcode
    TF->>AZ: Refresh state via Azure AD auth
    TF-->>PS: Exit 0 (clean) or 2 (drift)
    opt Exit == 2
        PS->>NT: Send Teams MessageCard + SMTP HTML table
    end
```
