resource "authentik_property_mapping_source_scim" "member_number_only" {
  name       = "radix: users are m<member number>"
  expression = <<-EOT
    if not regex_match(properties.get("username", ""), ${jsonencode(local.radix_username_pattern)}):
        raise ValueError(f"radix may only push users whose userName is m<member number>, not {properties.get('username')!r}")
    return None
  EOT
}

resource "authentik_property_mapping_source_scim" "radix_groups_only" {
  name       = "radix: groups OpenTofu does not own"
  expression = <<-EOT
    name = properties.get("name", "")
    if name in ${jsonencode(local.reserved_group_names)} or name == ${jsonencode(local.admins.groups)} or name.startswith(tuple(${jsonencode([local.access_prefix, local.admin_subgroup_prefix])})):
        raise ValueError(f"radix may not push the group {name!r}: OpenTofu owns it")
    return None
  EOT
}

resource "authentik_property_mapping_source_scim" "personal_email" {
  name       = "radix: personal address as upn"
  expression = <<-EOT
    addresses = {email.get("type"): email.get("value") or "" for email in data.get("emails") or []}
    association_domain = addresses.get("work", "").rpartition("@")[2].lower()
    personal = addresses.get("home", "")
    if personal.lower().endswith(f"@{association_domain}"):
        personal = ""
    return {"attributes": {"upn": personal or None}}
  EOT
}

resource "authentik_source_scim" "radix" {
  name = "radix"
  slug = "radix"

  property_mappings = [
    authentik_property_mapping_source_scim.member_number_only.id,
    authentik_property_mapping_source_scim.personal_email.id,
  ]
  property_mappings_group = [authentik_property_mapping_source_scim.radix_groups_only.id]
}

data "restful_resource" "scim_radix_token" {
  id                   = "/api/v3/core/tokens/${authentik_source_scim.radix.token}/view_key/"
  use_sensitive_output = true
}

resource "vault_kv_secret_v2" "scim_radix" {
  mount = vault_mount.authentik.path
  name  = "radix/scim"

  data_json = jsonencode({
    url   = authentik_source_scim.radix.scim_url
    token = data.restful_resource.scim_radix_token.sensitive_output.key
  })
}
