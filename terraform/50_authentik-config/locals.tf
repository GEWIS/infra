locals {
  kubeconfig_path = coalesce(var.kubeconfig_path, "${path.module}/../../.kube/config")

  access_prefix = "access-"
  organ_prefix  = "organ-"
  admin_group   = "cbcadmin"

  admins         = yamldecode(file("${path.module}/admins.yaml"))
  admin_teams    = toset(local.admins.teams)
  admin_groups   = setunion([local.admin_group], local.admin_teams)
  admin_accounts = { for account, teams in local.admins.accounts : account => tolist(teams) }

  app_files = {
    for file in fileset("${path.module}/apps", "*.yaml") :
    trimsuffix(file, ".yaml") => yamldecode(file("${path.module}/apps/${file}"))
  }

  apps = {
    for slug, raw in local.app_files : slug => {
      name                  = raw.name
      type                  = raw.type
      url                   = raw.url
      launch_url            = try(raw.launch_url, raw.url)
      redirect_uris         = tolist(try(raw.redirect_uris, []))
      namespace             = try(raw.namespace, null)
      access_token_validity = try(raw.access_token_validity, null)
      access                = tomap({ for grant, members in try(raw.access, {}) : grant => tolist(members) })
    }
  }

  oidc_apps  = { for slug, app in local.apps : slug => app if app.type == "oidc" }
  proxy_apps = { for slug, app in local.apps : slug => app if app.type == "proxy" }

  access_groups = merge([
    for slug, app in local.apps : {
      for grant, members in app.access : "${local.access_prefix}${slug}-${grant}" => {
        app     = slug
        grant   = grant
        members = members
      }
    }
  ]...)

  organ_groups = toset(flatten([
    for group in values(local.access_groups) : [
      for member in group.members : member if startswith(member, local.organ_prefix)
    ]
  ]))

  access_parents = {
    for member in setunion(local.admin_groups, local.organ_groups) : member => [
      for name, group in local.access_groups : name if contains(group.members, member)
    ]
  }
}
