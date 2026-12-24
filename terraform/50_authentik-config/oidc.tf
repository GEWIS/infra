data "authentik_flow" "authorization" {
  slug = "default-provider-authorization-implicit-consent"
}

data "authentik_flow" "invalidation" {
  slug = "default-provider-invalidation-flow"
}

data "authentik_certificate_key_pair" "signing" {
  name = "authentik Self-signed Certificate"
}

data "authentik_property_mapping_provider_scope" "oidc" {
  managed_list = [
    "goauthentik.io/providers/oauth2/scope-openid",
    "goauthentik.io/providers/oauth2/scope-email",
    "goauthentik.io/providers/oauth2/scope-profile",
    "goauthentik.io/providers/oauth2/scope-offline_access",
  ]
}

resource "authentik_property_mapping_provider_scope" "entitlements" {
  for_each = local.oidc_apps

  name        = "${each.key}: entitlements"
  scope_name  = "entitlements"
  description = "Access to ${each.value.name}"
  expression  = "return {\"entitlements\": [group.name for group in request.user.all_groups() if group.name in ${jsonencode([for name, group in local.access_groups : name if group.app == each.key])}]}"
}

resource "random_password" "oidc_client_secret" {
  for_each = local.oidc_apps

  length  = 64
  special = false
}

resource "authentik_provider_oauth2" "oidc" {
  for_each = local.oidc_apps

  name          = each.key
  client_id     = each.key
  client_secret = random_password.oidc_client_secret[each.key].result
  client_type   = "confidential"

  authorization_flow = data.authentik_flow.authorization.id
  invalidation_flow  = data.authentik_flow.invalidation.id
  signing_key        = data.authentik_certificate_key_pair.signing.id
  grant_types        = ["authorization_code", "refresh_token"]

  property_mappings = concat(
    data.authentik_property_mapping_provider_scope.oidc.ids,
    [authentik_property_mapping_provider_scope.entitlements[each.key].id],
  )

  allowed_redirect_uris = [
    for uri in each.value.redirect_uris : {
      matching_mode     = "strict"
      redirect_uri_type = "authorization"
      url               = uri
    }
  ]
}
