resource "authentik_rbac_role" "viewer" {
  name = "viewer"
}

resource "authentik_rbac_permission_role" "viewer" {
  for_each = toset([
    "authentik_rbac.access_admin_interface",
    "authentik_core.view_user",
    "authentik_core.view_group",
    "authentik_core.view_application",
    "authentik_providers_oauth2.view_oauth2provider",
    "authentik_providers_proxy.view_proxyprovider",
    "authentik_outposts.view_outpost",
    "authentik_flows.view_flow",
    "authentik_events.view_event",
  ])

  role       = authentik_rbac_role.viewer.id
  permission = each.value
}

resource "authentik_group" "access" {
  for_each = local.access_groups

  name = each.key

  lifecycle {
    precondition {
      condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", each.value.grant))
      error_message = "apps/${each.value.app}.yaml: grant ${each.value.grant} must be [<scope>-]<level> in lowercase, see docs/auth/groups.md."
    }
    precondition {
      condition     = alltrue([for member in each.value.members : contains(local.admin_teams, member) || startswith(member, local.organ_prefix)])
      error_message = "apps/${each.value.app}.yaml: members of ${each.key} must be ${local.organ_prefix}* groups or teams from admins.yaml."
    }
  }
}

resource "authentik_group" "admin" {
  for_each = local.admin_groups

  name    = each.key
  roles   = each.key == local.admin_group ? [authentik_rbac_role.viewer.id] : []
  parents = [for name in local.access_parents[each.key] : authentik_group.access[name].id]

  lifecycle {
    precondition {
      condition     = each.key == local.admin_group || startswith(each.key, "${local.admin_group}-")
      error_message = "admins.yaml: team ${each.key} must be named ${local.admin_group}-<team>."
    }
  }
}

resource "authentik_group" "organ" {
  for_each = local.organ_groups

  name    = each.key
  parents = [for name in local.access_parents[each.key] : authentik_group.access[name].id]

  lifecycle {
    ignore_changes = [attributes, users]
  }
}

resource "authentik_user" "admin" {
  for_each = local.admin_accounts

  username = each.key
  name     = each.key
  groups   = [for group in concat([local.admin_group], each.value) : authentik_group.admin[group].id]

  lifecycle {
    precondition {
      condition     = can(regex("^a[0-9]+$", each.key))
      error_message = "admins.yaml: account ${each.key} must be named a<member number>."
    }
  }
}
