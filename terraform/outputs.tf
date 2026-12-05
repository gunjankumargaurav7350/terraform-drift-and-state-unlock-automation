output "resource_group_id" {
  description = "Resource ID of the created Resource Group."
  value       = azurerm_resource_group.this.id
}

output "storage_account_id" {
  description = "Resource ID of the remote state Storage Account."
  value       = azurerm_storage_account.state.id
}

output "state_container_name" {
  description = "Private container name for Terraform remote state."
  value       = azurerm_storage_container.tfstate.name
}
