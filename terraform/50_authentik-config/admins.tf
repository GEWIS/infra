data "authentik_groups" "admin_source" {
  search = local.admins.source

  lifecycle {
    precondition {
      condition     = !startswith(local.admins.source, local.access_prefix) && !contains(local.reserved_group_names, local.admins.source)
      error_message = "admins.yaml: source must be a radix group."
    }
    precondition {
      condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", local.admins.groups)) && !startswith(local.admins.groups, local.access_prefix)
      error_message = "admins.yaml: groups must be lowercase words joined by dashes and must not start with ${local.access_prefix}."
    }
  }
}

locals {
  admins = yamldecode(file("${path.module}/admins.yaml"))

  admin_subgroup_prefix = "${local.admins.groups}-"

  admin_roles = {
    viewer = authentik_rbac_role.viewer.id
  }

  admin_source_groups = {
    for group in data.authentik_groups.admin_source.groups : group.name => group
    if group.name == local.admins.source || startswith(group.name, "${local.admins.source}_")
  }

  admin_accounts = {
    for owner in try(local.admin_source_groups[local.admins.source].users_obj, []) :
    "a${trimprefix(owner.username, "m")}" => owner if owner.is_active
  }

  admin_groups = merge(
    { (local.admins.groups) = [] },
    { for name in local.access_members : name => [] if startswith(name, local.admin_subgroup_prefix) },
    {
      for name, group in local.admin_source_groups :
      "${local.admins.groups}${lower(replace(trimprefix(name, local.admins.source), "_", "-"))}" => [for user in group.users_obj : user.username if user.is_active]
    },
  )
}

resource "authentik_group" "admin" {
  for_each = local.admin_groups

  name    = each.key
  roles   = each.key == local.admins.groups ? [for role in local.admins.roles : local.admin_roles[role]] : []
  parents = [for name in local.access_parents[each.key] : authentik_group.access[name].id]

  lifecycle {
    precondition {
      condition     = alltrue([for role in local.admins.roles : contains(keys(local.admin_roles), role)])
      error_message = "admins.yaml: roles must be among ${join(", ", keys(local.admin_roles))}."
    }
  }
}

resource "authentik_user" "admin" {
  for_each = local.admin_accounts

  username = each.key
  name     = each.value.name
  email    = each.value.email
  path     = "admins"

  attributes = jsonencode({
    admin_owner = each.value.username
  })

  groups = [
    for name, owners in local.admin_groups : authentik_group.admin[name].id
    if contains(owners, each.value.username)
  ]

  lifecycle {
    precondition {
      condition     = can(regex(local.radix_username_pattern, each.value.username))
      error_message = "${local.admins.source}: member ${each.value.username} is not m<member number>, so it cannot get an admin account."
    }
  }
}

resource "restful_operation" "admin_invitation" {
  for_each = authentik_user.admin

  path   = "/api/v3/core/users/${each.value.id}/recovery_email/"
  method = "POST"
  body = {
    email_stage    = authentik_stage_email.account.id
    token_duration = "days=3"
  }

  lifecycle {
    ignore_changes = [body]
  }
}
