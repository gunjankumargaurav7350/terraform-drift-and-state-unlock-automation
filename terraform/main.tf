module "resource_groups" {
  source   = "./modules/resource_group"
  for_each = var.resource_groups

  name     = each.key
  location = coalesce(each.value.location, var.default_location)
  tags     = merge({ ManagedBy = "Terraform" }, each.value.tags)
}

module "state_storage" {
  source   = "./modules/storage_account"
  for_each = var.state_storage_accounts

  name                = each.key
  resource_group_name = module.resource_groups[each.value.resource_group_key].name
  location            = module.resource_groups[each.value.resource_group_key].location
  replication_type    = each.value.replication_type
  container_names     = each.value.container_names
  tags                = merge({ ManagedBy = "Terraform" }, each.value.tags)
}
