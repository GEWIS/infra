locals {
  openbao_app         = "cbc-openbao"
  openbao_login_group = "${local.access_prefix}${local.openbao_app}-login"
}

resource "vault_jwt_auth_backend_role" "authentik" {
  backend   = "oidc"
  role_name = "authentik"
  role_type = "oidc"

  user_claim            = "preferred_username"
  oidc_scopes           = ["openid", "profile", "email", "entitlements"]
  allowed_redirect_uris = local.apps[local.openbao_app].redirect_uris

  bound_claims = {
    entitlements = authentik_group.access[local.openbao_login_group].name
  }

  token_policies = ["ssh-sign-admin"]
  token_ttl      = 3600
}

resource "vault_generic_endpoint" "oidc_config" {
  path                 = "auth/oidc/config"
  ignore_absent_fields = true
  disable_delete       = true

  data_json = jsonencode({
    oidc_discovery_url = "${var.authentik_url}/application/o/${authentik_application.app[local.openbao_app].slug}/"
    bound_issuer       = "${var.authentik_url}/application/o/${authentik_application.app[local.openbao_app].slug}/"
    oidc_client_id     = authentik_provider_oauth2.oidc[local.openbao_app].client_id
    oidc_client_secret = random_password.oidc_client_secret[local.openbao_app].result
    default_role       = vault_jwt_auth_backend_role.authentik.role_name
  })
}
