# ==============================================================================
# File       : live/40-app/outputs.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Print the site address and the names used for checking.
# Tech Stack : Terraform
# ==============================================================================

output "customer_page" {
  value = local.site_url
}

output "owner_page" {
  value = "${local.site_url}/owner"
}

output "cluster_name" {
  value = module.ecs.cluster_name
}

output "log_groups" {
  value = module.ecs.log_groups
}
