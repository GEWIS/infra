# Groups

Every group in authentik is one of three kinds, and its name says which. The
prefix decides who owns the group and whether anything may grant permissions
to it.

| Kind | Name | Owner | Members |
| --- | --- | --- | --- |
| organisational | `organ-<organ>[-<subgroup>]`, e.g. `organ-cbc`, `organ-abc-crm` | radix, over SCIM | people |
| admin | `cbcadmin`, `cbcadmin-<team>`, e.g. `cbcadmin-infra` | `terraform/50_authentik-config` | a-accounts |
| access | `access-<app>[-<scope>]-<level>`, e.g. `access-longhorn-admin` | `terraform/50_authentik-config` | groups |

## Access groups are the only grant path

Applications, policy bindings, claims and app role mappings only ever name
access groups. Organisational and admin groups never appear in them: they say
who someone is, and access groups say what that buys them.

- `<app>` is the application, `<level>` is the app's own word for the access
  it grants — `viewer`, `editor`, `admin`, `login` — so mapping a group to an
  app role is a lookup, never a translation.
- `<scope>` narrows an app that has several parts, such as one Grafana
  organization: `access-grafana-abc-crm-viewer`, `access-grafana-cbc-editor`.
- Members of an access group are groups, never individual users. Granting an
  app to a team is one membership; who belongs to the team is decided where
  the team is owned.

Grafana still takes its organizations from the Keycloak client roles
`GRAFANA-<TENANT>-RO/RW`; see [Observability](../observability/verifying.md).

## Admin groups hold the a-accounts

a-accounts (`a<member number>`) are authentik's only local users. Every one is
a member of `cbcadmin`, which holds the read-only `viewer` role, and of the
`cbcadmin-<team>` groups for the work it does, as listed in `admins.yaml`.
Access groups take `cbcadmin-<team>` groups as members, never `cbcadmin`
itself.

## How the convention is enforced

`terraform/50_authentik-config` derives every group from its data files — see
[Applications](applications.md):

- an app's `access` entries in `apps/<slug>.yaml` become the access groups
  `access-<slug>-<grant>`, so no access group can be named any other way;
- their members are `organ-*` groups or teams from `admins.yaml`; membership
  is a parent link on the member group, which is how an organisational group
  gets access without anyone listing its people;
- applications are bound to their access groups with group bindings, which
  admit members of descendant groups too;
- each OIDC app's `entitlements` claim lists the user's access groups for that
  app, inherited ones included, and nothing else — clients read that claim
  instead of `groups`;
- preconditions refuse a grant that is not lowercase `[<scope>-]<level>`, an
  access-group member that is neither `organ-*` nor a declared team, a team
  outside `cbcadmin-*`, and an a-account not named `a<number>`.

Terraform owns only the parent links of `organ-*` groups; their names,
attributes and members stay with radix. An apply that changes a group's
parents writes its members back as they were read during the plan, so a SCIM
change to that group in between is undone until radix pushes it again.

SCIM correlates and deletes groups tenant-wide by display name, so radix never
creates a group starting with `access-` or `cbcadmin`.
