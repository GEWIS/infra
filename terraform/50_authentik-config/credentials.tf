locals {
  credential_apps = { for slug, app in local.oidc_apps : slug => app if app.namespace != null }

  credential_namespaces = {
    for namespace in distinct([for app in values(local.credential_apps) : app.namespace]) : namespace => [
      for slug, app in local.credential_apps : vault_policy.oidc_client_read[slug].name if app.namespace == namespace
    ]
  }
}

resource "vault_mount" "authentik" {
  path        = "authentik"
  type        = "kv-v2"
  description = "authentik OIDC client credentials, one path per consuming namespace."
}

resource "vault_kv_secret_v2" "oidc_client" {
  for_each = local.credential_apps

  mount = vault_mount.authentik.path
  name  = "${each.value.namespace}/${each.key}"

  data_json = jsonencode({
    client_id     = authentik_provider_oauth2.oidc[each.key].client_id
    client_secret = random_password.oidc_client_secret[each.key].result
    issuer        = "${var.authentik_url}/application/o/${authentik_application.app[each.key].slug}/"
  })
}

resource "vault_policy" "oidc_client_read" {
  for_each = local.credential_apps

  name = "authentik-${each.value.namespace}-${each.key}"

  policy = <<-EOT
    path "${vault_mount.authentik.path}/data/${each.value.namespace}/${each.key}" {
      capabilities = ["read"]
    }

    path "${vault_mount.authentik.path}/metadata/${each.value.namespace}/${each.key}" {
      capabilities = ["read"]
    }
  EOT
}

resource "vault_kubernetes_auth_backend_role" "namespace" {
  for_each = local.credential_namespaces

  backend   = "kubernetes"
  role_name = "authentik-${each.key}"

  bound_service_account_names      = ["*"]
  bound_service_account_namespaces = [each.key]

  token_policies = each.value
  token_ttl      = 3600
}
