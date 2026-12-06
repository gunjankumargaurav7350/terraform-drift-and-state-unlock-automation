variable "name" {
  type        = string
  description = "Globally unique Storage Account name."
}

variable "resource_group_name" {
  type        = string
  description = "Resource Group name."
}

variable "location" {
  type        = string
  description = "Azure region."
}

variable "replication_type" {
  type        = string
  description = "Storage replication tier (LRS, GRS, ZRS)."
  default     = "GRS"
}

variable "container_names" {
  type        = list(string)
  description = "Private blob containers to create inside the Storage Account."
  default     = ["tfstate"]
}

variable "tags" {
  type        = map(string)
  description = "Resource tags."
  default     = {}
}
