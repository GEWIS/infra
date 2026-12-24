data "authentik_flow" "user_settings" {
  slug = "default-user-settings-flow"
}

locals {
  identification_stages = {
    login = {
      name           = "gewis-identification"
      password_stage = authentik_stage_password.password.id
      recovery_flow  = authentik_flow.forgot_password.uuid
    }
    forgot_password = {
      name           = "gewis-forgot-password-identification"
      password_stage = null
      recovery_flow  = null
    }
  }

  password_policies = {
    member = { name = "gewis-password-strength", length = 12 }
    admin  = { name = "gewis-admin-password-strength", length = 16 }
  }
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

resource "authentik_stage_identification" "stage" {
  for_each = local.identification_stages

  name                      = each.value.name
  user_fields               = ["username", "email", "upn"]
  case_insensitive_matching = true

  password_stage = each.value.password_stage
  recovery_flow  = each.value.recovery_flow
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
    0 = authentik_stage_identification.stage["login"].id
    1 = authentik_stage_authenticator_validate.mfa.id
    2 = authentik_stage_user_login.login.id
  }

  target = authentik_flow.authentication.uuid
  stage  = each.value
  order  = each.key
}

resource "authentik_policy_password" "strength" {
  for_each = local.password_policies

  name             = each.value.name
  error_message    = "Use at least ${each.value.length} characters, and nothing easy to guess."
  length_min       = each.value.length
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
  for_each = { member = "gewis-new-password", admin = "gewis-new-admin-password" }

  name                = each.value
  fields              = [for field in authentik_stage_prompt_field.password : field.id]
  validation_policies = [authentik_policy_password.strength[each.key].id]
}

resource "authentik_stage_user_write" "password" {
  name               = "gewis-write-password"
  user_creation_mode = "never_create"
}

resource "authentik_stage_email" "account" {
  name                = "gewis-account-email"
  use_global_settings = true
  subject             = "Set the password of your GEWIS account"
  template            = "email/password_reset.html"
}

resource "authentik_flow" "forgot_password" {
  name           = "GEWIS forgot password"
  title          = "Reset your password"
  slug           = "gewis-forgot-password"
  designation    = "recovery"
  authentication = "require_unauthenticated"
}

resource "authentik_stage_deny" "no_personal_email" {
  name         = "gewis-no-personal-email"
  deny_message = "This account has no personal email address to send a link to. Contact the CBC."
}

resource "authentik_policy_expression" "to_personal_email" {
  name       = "gewis-mail-to-personal-address"
  expression = <<-EOT
    user = request.context["pending_user"]
    if not user.pk:
        return True
    request.context["flow_plan"].context["email"] = user.attributes.get("upn")
    return bool(user.attributes.get("upn")) and user.path != ${jsonencode(local.admin_user_path)}
  EOT
}

resource "authentik_policy_expression" "email_confirmed" {
  name       = "gewis-email-confirmed"
  expression = <<-EOT
    token = request.context.get("is_restored")
    return bool(token) and token.user.pk == request.context["pending_user"].pk
  EOT
}

locals {
  forgot_password_stages = {
    0 = { stage = authentik_stage_identification.stage["forgot_password"].id, policy = null, negate = false }
    1 = { stage = authentik_stage_email.account.id, policy = authentik_policy_expression.to_personal_email.id, negate = false }
    2 = { stage = authentik_stage_deny.no_personal_email.id, policy = authentik_policy_expression.email_confirmed.id, negate = true }
    3 = { stage = authentik_stage_authenticator_validate.mfa.id, policy = authentik_policy_expression.email_confirmed.id, negate = false }
    4 = { stage = authentik_stage_prompt.new_password["member"].id, policy = authentik_policy_expression.email_confirmed.id, negate = false }
    5 = { stage = authentik_stage_user_write.password.id, policy = authentik_policy_expression.email_confirmed.id, negate = false }
    6 = { stage = authentik_stage_user_login.login.id, policy = authentik_policy_expression.email_confirmed.id, negate = false }
  }
}

resource "authentik_flow_stage_binding" "forgot_password" {
  for_each = local.forgot_password_stages

  target               = authentik_flow.forgot_password.uuid
  stage                = each.value.stage
  order                = each.key
  evaluate_on_plan     = false
  re_evaluate_policies = true
}

resource "authentik_policy_binding" "forgot_password" {
  for_each = { for order, step in local.forgot_password_stages : order => step if order != "0" }

  target = authentik_flow_stage_binding.forgot_password[each.key].id
  policy = each.value.policy
  negate = each.value.negate
  order  = 0
}

resource "authentik_brand" "gewis" {
  domain           = local.authentik_host
  branding_title   = "GEWIS"
  branding_logo    = "/static/dist/assets/icons/icon_left_brand.svg"
  branding_favicon = "/static/dist/assets/icons/icon.png"

  flow_authentication = authentik_flow.authentication.uuid
  flow_recovery       = authentik_flow.forgot_password.uuid
  flow_invalidation   = data.authentik_flow.invalidation.id
  flow_user_settings  = data.authentik_flow.user_settings.id
}
