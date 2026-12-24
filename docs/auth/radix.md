# Radix

radix pushes people and their groups into authentik over SCIM. The source is
`authentik_source_scim.radix` in `terraform/50_authentik-config/scim.tf`; its URL
and token are in OpenBao at `authentik/radix/scim`.

## What radix sends

| Object | Field | Value |
| --- | --- | --- |
| user | `userName` | the member number, digits only |
| user | `displayName`, `name.formatted` | the member's name |
| user | `emails` | one primary address |
| user | `active` | `false` for a member who left |
| group | `displayName` | any name, e.g. `BODY_CBC`; subgroups extend it with `_`, e.g. `BODY_CBC_INFRA` |
| group | `members` | the SCIM IDs of its users |

Members leave a group through `PATCH` with a `remove` operation. A full `PUT`
with an empty member list leaves the members in place, because authentik only
replaces members when the list is non-empty. OpenTofu never writes the members
of a radix group — see [Groups](groups.md).

## What authentik refuses

A SCIM push for a username or group name that already exists takes over that
object. Two property mappings on the source therefore refuse, with an error,
every user whose `userName` is not a member number and every group with a name
OpenTofu owns: `access-*`, `cbcadmin` and `cbcadmin-*`, `terraform` and
`authentik Admins`. Without them, the token could take over
`terraform`, an admin account such as `a10253`, or a group such as
`cbcadmin-infra`.
