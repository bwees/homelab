// Keyed the way Flux expects the data of its git pull secret.
output "secrets" {
  value = {
    for cluster, key in tls_private_key.flux : cluster => {
      "identity"     = key.private_key_openssh
      "identity.pub" = key.public_key_openssh
      "known_hosts"  = join("\n", [for host_key in data.github_ssh_keys.github.keys : "github.com ${host_key}"])
    }
  }
  sensitive = true
}
