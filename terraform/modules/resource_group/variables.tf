variable "name" {
  type        = string
  description = "Azure Resource Group name."
}

variable "location" {
  type        = string
  description = "Azure region for the Resource Group."
}

variable "tags" {
  type        = map(string)
  description = "Governance tags applied to the Resource Group."
  default     = {}
}
