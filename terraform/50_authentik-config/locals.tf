locals {
  access_prefix = "access-"

  reserved_group_names = ["terraform", "authentik Admins"]

  radix_username_pattern = "^m[0-9]+$"

  authentik_host = regex("^https?://([^/:]+)", var.authentik_url)[0]

  app_files = {
    for file in fileset("${path.module}/apps", "*/*.yaml") :
    "${dirname(file)}-${trimsuffix(basename(file), ".yaml")}" => {
      file = file
      raw  = yamldecode(file("${path.module}/apps/${file}"))
    }
  }

  apps = {
    for slug, app_file in local.app_files : slug => {
      file                  = app_file.file
      name                  = app_file.raw.name
      type                  = app_file.raw.type
      url                   = app_file.raw.url
      launch_url            = try(app_file.raw.launch_url, app_file.raw.url)
      redirect_uris         = tolist(try(app_file.raw.redirect_uris, []))
      namespace             = try(app_file.raw.namespace, null)
      access_token_validity = try(app_file.raw.access_token_validity, null)
      access                = tomap({ for grant, members in try(app_file.raw.access, {}) : grant => tolist(members) })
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

  access_members = toset(flatten([for group in values(local.access_groups) : group.members]))

  radix_members = setsubtract(local.access_members, keys(local.admin_groups))

  access_parents = {
    for member in setunion(keys(local.admin_groups), local.radix_members) : member => [
      for name, group in local.access_groups : name if contains(group.members, member)
    ]
  }
}
