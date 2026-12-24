locals {
  find_admin_account = <<-EOT
    owner = request.http_request.user.username
    admin = ak_user_by(username=f"a{owner[1:]}", path=${jsonencode(local.admin_user_path)}, attributes__admin_owner=owner)
  EOT

  admin_password_stages = {
    0 = { stage = authentik_stage_password.password.id, policy = authentik_policy_expression.admin_password["as_owner"].id }
    1 = { stage = authentik_stage_authenticator_validate.mfa.id, policy = null }
    2 = { stage = authentik_stage_authenticator_validate.mfa.id, policy = authentik_policy_expression.admin_password["as_admin_account"].id }
    3 = { stage = authentik_stage_prompt.new_password["admin"].id, policy = authentik_policy_expression.admin_password["admin_account_confirmed"].id }
    4 = { stage = authentik_stage_user_write.password.id, policy = authentik_policy_expression.admin_password["admin_account_confirmed"].id }
    5 = { stage = authentik_stage_user_login.login.id, policy = authentik_policy_expression.admin_password["admin_account_confirmed"].id }
  }
}

resource "authentik_policy_expression" "admin_password" {
  for_each = {
    has_admin_account = <<-EOT
      ${local.find_admin_account}
      return admin is not None
    EOT

    as_owner = <<-EOT
      request.context["flow_plan"].context["pending_user"] = ak_user_by(pk=request.http_request.user.pk)
      return True
    EOT

    as_admin_account = <<-EOT
      ${local.find_admin_account}
      if admin is None or request.context.get("auth_method") != "password":
          return False
      request.context["flow_plan"].context["pending_user"] = admin
      return True
    EOT

    admin_account_confirmed = <<-EOT
      ${local.find_admin_account}
      return admin is not None and request.context["pending_user"].pk == admin.pk and ak_user_has_authenticator(admin)
    EOT
  }

  name       = "gewis-admin-password-${replace(each.key, "_", "-")}"
  expression = each.value
}

resource "authentik_flow" "admin_password" {
  name           = "GEWIS admin password"
  title          = "Set the password of your admin account"
  slug           = "gewis-admin-password"
  designation    = "stage_configuration"
  authentication = "require_authenticated"
}

resource "authentik_flow_stage_binding" "admin_password" {
  for_each = local.admin_password_stages

  target               = authentik_flow.admin_password.uuid
  stage                = each.value.stage
  order                = each.key
  evaluate_on_plan     = false
  re_evaluate_policies = true
}

resource "authentik_policy_binding" "admin_password" {
  for_each = { for order, step in local.admin_password_stages : order => step if order != "1" }

  target = authentik_flow_stage_binding.admin_password[each.key].id
  policy = each.value.policy
  order  = 0
}

resource "authentik_application" "admin_password" {
  name            = "Set admin password"
  slug            = authentik_flow.admin_password.slug
  meta_launch_url = "${var.authentik_url}/if/flow/${authentik_flow.admin_password.slug}/"
}

resource "authentik_policy_binding" "has_admin_account" {
  for_each = {
    flow        = authentik_flow.admin_password.uuid
    application = authentik_application.admin_password.uuid
  }

  target = each.value
  policy = authentik_policy_expression.admin_password["has_admin_account"].id
  order  = 0
}
