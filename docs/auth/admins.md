# Admin accounts

An admin account is an extra authentik account that belongs to a person:
`a<member number>` (`m10253` gets `a10253`), with the owner's name and email
address but its own
password and second factor. `terraform/50_authentik-config/admins.yaml` says
where they come from:

```yaml
source: BODY_CBC    # the radix group whose members get one
groups: cbcadmin    # BODY_CBC_<NAME> becomes cbcadmin-<name>
roles: [viewer]     # authentik roles on the cbcadmin group
```

## Who gets an account

Every active member of `source` gets `a<member number>`, on path `admins`
with the attribute `admin_owner`. A member of a subgroup who is not in `source`
itself gets none. Someone who leaves `source` loses the account, with its
password and second-factor devices; someone who comes back gets a new one and a
new invitation. A missing or empty source group means no admin accounts, and
the rest of the root keeps applying.

## Which groups an account is in

`cbcadmin` holds every admin account and carries `roles` — `viewer` is the
read-only admin interface. Every subgroup `BODY_CBC_<Name>` radix pushes
becomes `cbcadmin-<name>` with the accounts of its members, lowercased with
`_` turned into `-`: `BODY_CBC_ChairSecretary` becomes
`cbcadmin-chairsecretary`. Access groups take these groups as members — see [Groups](groups.md).

The members come from one `authentik_groups` lookup, searching for the source
name and keeping only the source and names that start with `<source>_`. A
missing group gives an empty result rather than an error.

The plan fails when `source` is an access group, `terraform` or
`authentik Admins`, when `groups` is not lowercase words joined by dashes or starts with `access-`,
when a role is unknown, and when a member's username is not `m<member number>`.

## The invitation

When OpenTofu creates an account, `restful_operation.admin_invitation` calls
authentik's `recovery_email` API once, with the `gewis-account-email` stage and
a link valid for three days. authentik mails the owner a link to
`gewis-recovery`, where they set up a second factor and a password — see
[Logging in](login.md). Later runs send nothing; a recreated account has a new
ID and gets a new email.
