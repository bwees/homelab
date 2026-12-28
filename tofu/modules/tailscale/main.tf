resource "tailscale_acl" "acls" {
  acl = jsonencode({
    tagOwners : merge(
      {
        "tag:ci" : [var.admin],

        // platform tags
        // lets tofu mint the t3 VM key
        "tag:nixos" : [var.admin, "tag:kube-operator"],
        "tag:kube-operator" : [var.admin, "tag:kube-operator"],
        "tag:kube-service" : [var.admin, "tag:kube-operator"],
      },
      // cluster tags
      { for cluster in var.clusters : "tag:${cluster}" => [var.admin, "tag:kube-operator"] },
    ),

    acls : [
      {
        action : "accept",
        src : ["*"],
        dst : ["*:*"],
      },
    ],

    grants : [
      {
        // hail-mary's gatus sidecars read every cluster's routes through the operator API proxy
        src : ["tag:hail-mary"],
        dst : ["tag:kube-operator"],
        app : {
          "tailscale.com/cap/kubernetes" : [
            { impersonate : { groups : ["gatus-reader"] } },
          ],
        },
      },
    ],

    nodeAttrs : concat(
      [
        for mullvad_device in data.tailscale_device.mullvad_nodes : {
          target : [mullvad_device.addresses[0]],
          attr : ["mullvad"],
        }
      ],
      [
        {
          // t3 shares temporary review pages. A lookup by name fails before the VM exists, and the VM needs a key from this module.
          target : ["100.66.81.109"],
          attr : ["funnel"],
        },
      ],
    ),

    autoApprovers : {
      "exitNode" : ["tag:nixos", var.admin],
      "routes" : {
        // hail-mary IoT VLAN, advertised by homelab-router
        "192.168.30.0/24" : [var.admin],
      },
      "services" : {
        for cluster in var.clusters : "svc:${cluster}-ingress" => ["tag:kube-service"]
      },
    },
  })

  overwrite_existing_content = true
}

resource "tailscale_dns_preferences" "preferences" {
  magic_dns = true
}

// `t3 serve --tailscale-serve` needs tailnet HTTPS certificates.
resource "tailscale_tailnet_settings" "settings" {
  https_enabled = true
}

resource "tailscale_dns_nameservers" "nameservers" {
  nameservers = [
    "1.1.1.1",
    "1.0.0.1",
    "2606:4700:4700::1111",
    "2606:4700:4700::1001"
  ]
}

resource "tailscale_dns_search_paths" "search_paths" {
  search_paths = [
    "taila68cb8.ts.net",
    "tail5f8a8.ts.net"
  ]
}

data "tailscale_device" "mullvad_nodes" {
  for_each = var.mullvad_nodes

  name     = "${each.value}.${var.tailnet}"
  wait_for = "60s"
}

resource "tailscale_oauth_client" "operator" {
  description = "kubernetes operator"
  scopes      = ["devices:core", "auth_keys", "services"]
  tags        = ["tag:kube-operator"]
}

// cloud-init gives this key to the t3 VM on first boot.
resource "tailscale_tailnet_key" "t3" {
  description   = "t3 code guest"
  reusable      = true
  ephemeral     = false
  preauthorized = true
  expiry        = 7776000
  // a new root disk needs a valid key
  recreate_if_invalid = "always"
  tags                = ["tag:nixos"]

  // the creator must own tag:nixos first
  depends_on = [tailscale_acl.acls]
}
