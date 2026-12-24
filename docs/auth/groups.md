# Groups

Every group in authentik is one of three kinds. OpenTofu owns the admin and
access groups and recognises them by name; every other group belongs to radix,
whose names follow no fixed scheme. OpenTofu's names are lowercase, so a name
like `BODY_CBC_Chair` reads as radix's and `cbcadmin-infra` as OpenTofu's.

| Kind | Name | Owner | Members |
| --- | --- | --- | --- |
| radix | whatever radix names it, e.g. `BODY_CBC`, `BODY_CBC_Chair` | radix, over SCIM | people |
| admin | `cbcadmin` and its subgroups, e.g. `cbcadmin-infra` | `terraform/50_authentik-config` | admin accounts |
| access | `access-<app>[-<scope>]-<level>`, e.g. `access-cbc-longhorn-admin` | `terraform/50_authentik-config` | groups |

`terraform` and `authentik Admins` are neither: they belong to authentik's own
setup, and nothing may grant through them.

## Access groups are the only grant path

Applications, policy bindings, claims and app role mappings only ever name
access groups. Radix and admin groups never appear in them: they say
who someone is, and access groups say what that buys them.

- `<app>` is the application's slug, `<level>` is the app's own word for the
  access it grants — `viewer`, `editor`, `admin`, `login` — so mapping a group
  to an app role is a lookup, never a translation.
- `<scope>` narrows an app that has several parts, such as one Grafana
  organization: `access-cbc-grafana-abc-crm-viewer`.
- Members of an access group are groups, never individual users. Granting an
  app to a team is one membership; who belongs to the team is decided where
  the team is owned.

Grafana still takes its organizations from the Keycloak client roles
`GRAFANA-<TENANT>-RO/RW`; see [Observability](../observability/verifying.md).

## Admin groups follow radix

Every subgroup radix pushes under `BODY_CBC` becomes an admin group:
`BODY_CBC_Infra` becomes `cbcadmin-infra`, holding the a-accounts of its
members — see [Admin accounts](admins.md). Nobody lists teams by
hand. An admin group that an app's `access` names exists even when its
subgroup is gone, without members, so a deleted subgroup never stops a plan.

## How the convention is enforced

`terraform/50_authentik-config` derives every group from its data files — see
[Applications](applications.md):

- an app's `access` entries in `apps/<group>/<file>.yaml` become the access
  groups `access-<slug>-<grant>`, so no access group can be named any other way;
- their members are radix groups or admin groups; membership is a parent
  link on the member group, which is how a radix group gets access
  without anyone listing its people;
- applications are bound to their access groups with group bindings, which
  admit members of descendant groups too;
- each OIDC app's `entitlements` claim lists the user's access groups of that
  app, inherited ones included, and nothing else — clients read that claim
  instead of `groups`;
- preconditions refuse a grant that is not lowercase `[<scope>-]<level>`, two
  apps that produce the same access group, and an access-group member that is
  an access group, `terraform` or `authentik Admins`;
- the SCIM source refuses any group radix pushes with a name OpenTofu owns —
  see [Radix](radix.md).

## OpenTofu writes only the parent links of radix groups

radix creates, renames and deletes its groups and owns their members; OpenTofu
never creates one. For every existing radix group that an app's `access` names,
or that still has an access group as parent,
`restful_operation.radix_parents` sends a `PATCH` with only `parents` — the
access groups that name it, or none. A grant to a group radix has not pushed yet
takes effect on the first run after the push. Dropping the last grant clears the
group's parents and leaves the group and its members alone. Because the request
carries nothing but `parents`, an apply never writes members back.
