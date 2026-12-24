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
      error_message = "apps/${local.apps[each.value.app].file}: grant ${each.value.grant} must be [<scope>-]<level> in lowercase, see docs/auth/groups.md."
    }
    precondition {
      condition     = alltrue([for member in each.value.members : !startswith(member, local.access_prefix) && !contains(local.reserved_group_names, member)])
      error_message = "apps/${local.apps[each.value.app].file}: members of ${each.key} must be radix groups or ${local.admins.groups}[-*] groups from admins.yaml, not access groups or ${join(", ", local.reserved_group_names)}."
    }
    precondition {
      condition     = length(local.access_groups) == length(flatten([for app in values(local.apps) : keys(app.access)]))
      error_message = "Two apps produce the same access group name from their slug and grant; rename a grant or an app."
    }
  }
}

data "authentik_groups" "all" {
  include_users = false
}

locals {
  existing_access_group_ids = toset([
    for group in data.authentik_groups.all.groups : group.pk if startswith(group.name, local.access_prefix)
  ])

  existing_radix_groups = {
    for group in data.authentik_groups.all.groups : group.name => group
    if !startswith(group.name, local.access_prefix)
    && !contains(local.reserved_group_names, group.name)
    && group.name != local.admins.groups
    && !startswith(group.name, local.admin_subgroup_prefix)
  }

  radix_parent_links = {
    for name, group in local.existing_radix_groups : name => {
      pk      = group.pk
      parents = sort([for access in lookup(local.access_parents, name, []) : authentik_group.access[access].id])
    }
    if contains(local.radix_members, name) || length(setintersection(group.parents, local.existing_access_group_ids)) > 0
  }
}

resource "restful_operation" "radix_parents" {
  for_each = local.radix_parent_links

  path   = "/api/v3/core/groups/${each.value.pk}/"
  method = "PATCH"
  body = {
    parents = each.value.parents
  }
}

removed {
  from = authentik_group.organ

  lifecycle {
    destroy = false
  }
}
