# High-Level Design — Terraform Drift Detection & State Unlock

## Overview
Automated drift checking (`plan -detailed-exitcode`) and safe Azure Blob lease breaking backed by a Parent-Child Terraform remote state architecture.

## Parent & Child Module Architecture
The root `terraform/` directory acts strictly as the **Parent (Composition) Layer**, iterating over typed `map(object(...))` input variables using `for_each` to invoke focused **Child Modules** under `terraform/modules/`.

```mermaid
flowchart LR
    P["Parent Module (terraform/main.tf)"] -->|"for_each = var.resource_groups"| RG["Child: modules/resource_group"]
    P -->|"for_each = var.state_storage_accounts"| ST["Child: modules/storage_account"]
    ST --> CRON["Cron Drift Check (-detailed-exitcode)"]
    CRON -->|"Exit 2"| AL["Teams + SMTP Alert"]
```

## Why Parent/Child Modules with `for_each` + `map`?
1. **No Index-Shift Destruction:** Unlike `count`, removing a middle key from a `map(object(...))` only destroys that specific resource key without cascading replacements across sibling resources.
2. **Clear Ownership Boundaries:** Child modules own single-domain Azure resources and validation constraints, while the Parent layer wires cross-module dependencies (e.g., passing `module.resource_groups[each.value.rg_key].name` or `module.networks[each.value.vnet_key].subnet_ids`).
