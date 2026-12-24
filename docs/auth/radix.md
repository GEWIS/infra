# Radix

radix pushes people and their groups into authentik over SCIM. The source is
`authentik_source_scim.radix` in `terraform/50_authentik-config/scim.tf`; its URL
and token are in OpenBao at `authentik/radix/scim`.

## What radix sends

| Object | Field | Value |
| --- | --- | --- |
| user | `userName` | `m<member number>`, e.g. `m10253` |
| user | `displayName`, `name.formatted` | the member's name |
| user | `emails` | the alias `m<member number>@…` as primary (`work`), the private address as `home` |
| user | `active` | `false` for a member who left |
| group | `displayName` | a name fixed by radix: `BODY_<abbr>` with `_ChairSecretary`, function and custom groups under it (e.g. `BODY_CBC_Chair`), and `BOARD_*`, `MEMBER_*`, `GROUP_*`, `MEMBERS`, `GRADUATES`, `EVERYONE`, `KEYHOLDERS` |
| group | `members` | the SCIM IDs of its users |

The primary address becomes the user's `email`, and the `home` address the
attribute `upn`, which people can log in with and which receives password
resets — see [Logging in](login.md). A `home` address on the same domain as the
primary one is left out: it is a mailbox behind this login, and may be another
member's.

Members leave a group through `PATCH` with a `remove` operation. A full `PUT`
with an empty member list leaves the members in place, because authentik only
replaces members when the list is non-empty. OpenTofu never writes the members
of a radix group — see [Groups](groups.md).

## What authentik refuses

A SCIM push for a username or group name that already exists takes over that
object. Two property mappings on the source therefore refuse, with an error,
every user whose `userName` is not `m<member number>` and every group with a name
OpenTofu owns: `access-*`, `cbcadmin` and `cbcadmin-*`, `terraform` and
`authentik Admins`. Without them, the token could take over
`terraform`, an admin account such as `a10253`, or a group such as
`cbcadmin-infra`.
