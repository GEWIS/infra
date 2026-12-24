locals {
  provider_ids = merge(
    { for slug, provider in authentik_provider_oauth2.oidc : slug => provider.id },
    { for slug, provider in authentik_provider_proxy.client : slug => provider.id },
  )
}

resource "authentik_application" "app" {
  for_each = local.apps

  name              = each.value.name
  slug              = each.key
  protocol_provider = local.provider_ids[each.key]
  meta_launch_url   = each.value.launch_url

  lifecycle {
    precondition {
      condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", each.key))
      error_message = "apps/${each.value.file}: the directory and file name form the slug ${each.key}, which must be lowercase words joined by dashes."
    }
    precondition {
      condition     = contains(["oidc", "proxy"], each.value.type)
      error_message = "apps/${each.value.file}: type must be oidc or proxy."
    }
    precondition {
      condition     = each.value.type != "oidc" || length(each.value.redirect_uris) > 0
      error_message = "apps/${each.value.file}: an oidc app needs redirect_uris."
    }
  }
}

resource "authentik_policy_binding" "access" {
  for_each = local.access_groups

  target = authentik_application.app[each.value.app].uuid
  group  = authentik_group.access[each.key].id
  order  = index(sort(keys(local.apps[each.value.app].access)), each.value.grant)
}
