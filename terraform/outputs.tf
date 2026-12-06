output "resource_group_ids" {
  description = "Map of Resource Group IDs."
  value       = { for k, m in module.resource_groups : k => m.id }
}

output "state_storage_ids" {
  description = "Map of remote state Storage Account IDs."
  value       = { for k, m in module.state_storage : k => m.id }
}
