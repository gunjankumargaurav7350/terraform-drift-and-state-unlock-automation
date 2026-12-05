variable "location" {
  type        = string
  description = "Azure region where resources will be deployed."
  default     = "centralindia"
}

variable "environment" {
  type        = string
  description = "Deployment environment name (dev, uat, prod)."
  default     = "prod"
}

variable "resource_group_name" {
  type        = string
  description = "Name of the target Azure Resource Group."
  default     = "rg-drift-automation-prod"
}

variable "storage_account_name" {
  type        = string
  description = "Globally unique Azure Storage Account name for state/audit logs."
  default     = "stdriftstateprod001"
}

variable "owner" {
  type        = string
  description = "Owner team or email for resource tagging."
  default     = "cloud-devops-team"
}
