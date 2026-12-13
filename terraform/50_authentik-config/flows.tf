data "authentik_flow" "user_settings" {
  slug = "default-user-settings-flow"
}

resource "authentik_stage_authenticator_totp" "setup" {
  name   = "gewis-totp-setup"
  digits = "6"
}

resource "authentik_stage_authenticator_webauthn" "setup" {
  name = "gewis-webauthn-setup"
}

resource "authentik_stage_authenticator_validate" "mfa" {
  name                  = "gewis-mfa"
  device_classes        = ["static", "totp", "webauthn"]
  not_configured_action = "configure"
  configuration_stages = [
    authentik_stage_authenticator_totp.setup.id,
    authentik_stage_authenticator_webauthn.setup.id,
  ]
}

resource "authentik_stage_user_login" "login" {
  name = "gewis-login"
}

resource "authentik_stage_password" "password" {
  name = "gewis-password"
  backends = [
    "authentik.core.auth.InbuiltBackend",
    "authentik.core.auth.TokenBackend",
  ]
}

resource "authentik_stage_identification" "identification" {
  name           = "gewis-identification"
  user_fields    = ["username"]
  password_stage = authentik_stage_password.password.id
  recovery_flow  = authentik_flow.recovery.uuid
}

resource "authentik_flow" "authentication" {
  name           = "GEWIS login"
  title          = "Log in to GEWIS"
  slug           = "gewis-authentication"
  designation    = "authentication"
  authentication = "require_unauthenticated"
}

resource "authentik_flow_stage_binding" "authentication" {
  for_each = {
    0 = authentik_stage_identification.identification.id
    1 = authentik_stage_authenticator_validate.mfa.id
    2 = authentik_stage_user_login.login.id
  }

  target = authentik_flow.authentication.uuid
  stage  = each.value
  order  = each.key
}

resource "authentik_policy_password" "strength" {
  name             = "gewis-password-strength"
  error_message    = "Use at least 12 characters, and nothing easy to guess."
  length_min       = 12
  check_zxcvbn     = true
  amount_digits    = 0
  amount_lowercase = 0
  amount_symbols   = 0
  amount_uppercase = 0
}

resource "authentik_stage_prompt_field" "password" {
  for_each = {
    password        = { label = "New password", order = 0 }
    password_repeat = { label = "Repeat new password", order = 1 }
  }

  name      = "gewis-${each.key}"
  field_key = each.key
  label     = each.value.label
  type      = "password"
  required  = true
  order     = each.value.order
}

resource "authentik_stage_prompt" "new_password" {
  name                = "gewis-new-password"
  fields              = [for field in authentik_stage_prompt_field.password : field.id]
  validation_policies = [authentik_policy_password.strength.id]
}

resource "authentik_stage_user_write" "password" {
  name               = "gewis-write-password"
  user_creation_mode = "never_create"
}

resource "authentik_flow" "recovery" {
  name           = "GEWIS password reset"
  title          = "Set your password"
  slug           = "gewis-recovery"
  designation    = "recovery"
  authentication = "require_unauthenticated"
}

resource "authentik_flow_stage_binding" "recovery" {
  for_each = {
    0 = authentik_stage_prompt.new_password.id
    1 = authentik_stage_user_write.password.id
    2 = authentik_stage_authenticator_validate.mfa.id
    3 = authentik_stage_user_login.login.id
  }

  target = authentik_flow.recovery.uuid
  stage  = each.value
  order  = each.key
}

resource "authentik_brand" "gewis" {
  domain         = trimprefix(var.authentik_url, "https://")
  branding_title = "GEWIS"

  flow_authentication = authentik_flow.authentication.uuid
  flow_recovery       = authentik_flow.recovery.uuid
  flow_invalidation   = data.authentik_flow.invalidation.id
  flow_user_settings  = data.authentik_flow.user_settings.id
}
