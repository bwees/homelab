output "flux_deploy_keys" {
  value     = module.flux_deploy_keys.secrets
  sensitive = true
}

output "infisical_cluster_credentials" {
  value     = module.infisical.cluster_credentials
  sensitive = true
}
