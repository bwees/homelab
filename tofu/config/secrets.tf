resource "random_password" "volsync_heartbeat" {
  length  = 40
  special = false
}

resource "random_password" "forgejo_admin" {
  length  = 40
  special = false
}

resource "random_password" "volsync_futo_restic" {
  length  = 32
  special = false
}

// bcrypt_hash stays the same across applies, so the htpasswd file does not change.
resource "random_password" "restic_eridani_login" {
  length  = 40
  special = false
}

resource "random_password" "volsync_eridani_restic" {
  length  = 32
  special = false
}

// Every folder the clusters read from Infisical. Folders are named after the app that
// consumes them, secret names describe the value, and each ExternalSecret maps them
// onto whatever keys its app expects.
module "infisical_secrets" {
  source = "../modules/infisical-secrets"

  project_id       = module.infisical.project_id
  environment_slug = module.infisical.environment_slug

  folders = [
    "/bind9",
    "/cah",
    "/envoy-dfp",
    "/gatus",
    "/github-status",
    "/gickup",
    "/magpie",
    "/pinchflat",
    "/readme-stats",
    "/volsync/nas",
    "/zulip-demo",
  ]

  secrets = merge(
    {
      "/cert-manager" = {
        CLOUDFLARE_API_TOKEN = module.api_tokens.tokens["cert_manager"]
      }
      "/external-dns" = {
        CLOUDFLARE_API_TOKEN = module.api_tokens.tokens["external_dns"]
      }
      "/forgejo" = {
        ADMIN_PASSWORD = random_password.forgejo_admin.result
      }
      "/gatus" = {
        VOLSYNC_HEARTBEAT_TOKEN = random_password.volsync_heartbeat.result
      }
      "/pages-deployment" = {
        CLOUDFLARE_API_TOKEN = module.api_tokens.tokens["pages_deployment"]
      }
      "/restic-eridani" = {
        HTPASSWD = "volsync:${random_password.restic_eridani_login.bcrypt_hash}"
      }
      "/tailscale-operator" = {
        CLIENT_ID     = module.tailscale.operator_client_id
        CLIENT_SECRET = module.tailscale.operator_client_secret
      }
      "/t3" = {
        TAILSCALE_AUTHKEY = module.tailscale.t3_auth_key
      }
      "/unifi-ddns" = {
        CLOUDFLARE_API_TOKEN = module.api_tokens.tokens["unifi_ddns"]
      }
      "/volsync/b2" = {
        REPOSITORY        = module.restic.repository
        ACCESS_KEY_ID     = module.restic.key_id
        SECRET_ACCESS_KEY = module.restic.application_key
      }
      "/volsync/eridani" = {
        USERNAME        = "volsync"
        PASSWORD        = random_password.restic_eridani_login.result
        RESTIC_PASSWORD = random_password.volsync_eridani_restic.result
      }
      // API_KEY is the futo-backups standalone API key, entered by hand
      "/volsync/futo-backups" = {
        RESTIC_PASSWORD = random_password.volsync_futo_restic.result
      }
    },
    { for cluster in local.clusters : "/github-webhook/${cluster}" => { WEBHOOK_TOKEN = module.flux_webhooks.tokens[cluster] } },
  )
}
