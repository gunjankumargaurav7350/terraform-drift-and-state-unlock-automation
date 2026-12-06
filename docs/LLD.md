# Low-Level Design — Terraform Drift Detection & State Unlock

## Parent Input Maps (`terraform/variables.tf`)
- `var.resource_groups`: `map(object({ location, tags }))`
- `var.state_storage_accounts`: `map(object({ resource_group_key, replication_type, container_names, tags }))`

## Child Module Inventory (`terraform/modules/`)
| Child Module | Resources Provisioned | Key Outputs |
| :--- | :--- | :--- |
| `modules/resource_group` | `azurerm_resource_group` | `id`, `name`, `location` |
| `modules/storage_account` | `azurerm_storage_account`, `azurerm_storage_container` (via `toset`) | `id`, `container_ids` |

## Execution & Provisioning Sequence
```mermaid
sequenceDiagram
    autonumber
    participant P as Parent (terraform/)
    participant RG as modules/resource_group
    participant ST as modules/storage_account
    participant PS as Detect-DriftAndNotify.ps1
    P->>RG: for_each var.resource_groups
    P->>ST: for_each var.state_storage_accounts
    PS->>P: terraform plan -detailed-exitcode
```
