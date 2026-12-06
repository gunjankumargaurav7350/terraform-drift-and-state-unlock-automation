output "id" {
  description = "Resource ID of the Storage Account."
  value       = azurerm_storage_account.this.id
}

output "container_ids" {
  description = "Map of created private container IDs."
  value       = { for k, c in azurerm_storage_container.this : k => c.id }
}
