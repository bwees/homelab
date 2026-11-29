data "github_ssh_keys" "github" {}

resource "tls_private_key" "flux" {
  for_each = var.clusters

  algorithm = "ED25519"
}

resource "github_repository_deploy_key" "flux" {
  for_each = var.clusters

  title      = "flux-${each.key}"
  repository = var.repository
  key        = tls_private_key.flux[each.key].public_key_openssh
  read_only  = true
}
