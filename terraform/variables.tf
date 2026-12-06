variable "default_location" {
  type        = string
  description = "Default Azure region."
  default     = "centralindia"
}

variable "resource_groups" {
  type = map(object({
    location = optional(string)
    tags     = optional(map(string), {})
  }))
  description = "Map of Resource Groups hosting remote state storage."
  default = {
    "rg-drift-automation-prod" = {
      location = "centralindia"
      tags     = { Environment = "prod", Purpose = "DriftAndStateUnlock" }
    }
  }
}

variable "state_storage_accounts" {
  type = map(object({
    resource_group_key = string
    replication_type   = optional(string, "GRS")
    container_names    = optional(list(string), ["tfstate"])
    tags               = optional(map(string), {})
  }))
  description = "Map of hardened Terraform state Storage Accounts."
  default = {
    "stdriftstateprod001" = {
      resource_group_key = "rg-drift-automation-prod"
      replication_type   = "GRS"
      container_names    = ["tfstate", "tfstate-archive"]
    }
  }
}
