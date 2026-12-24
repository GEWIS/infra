# Admin accounts

An admin account is an extra authentik account that belongs to a person:
`a<member number>` (`m10253` gets `a10253`), with the owner's name but its own
password and second factor. Its address `a10253@gewis.nl` only identifies it to
applications; there is no mailbox behind it.
`terraform/50_authentik-config/admins.yaml` says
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
password and second-factor devices; someone who comes back gets a new one and
sets it up again. A missing or empty source group means no admin accounts, and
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

## Setting the password

The owner sets it from their own member account. **Set admin password** is a
tile in authentik's application overview that only members with an admin
account see; it opens `gewis-admin-password`, declared in `admin-password.tf`:

1. the owner's own password and second factor, again;
2. the admin account's second factor, or setting one up when it has none;
3. a new password of at least 16 characters that is not easy to guess.

The browser is then logged in as the admin account. The same tile resets a
forgotten password. From then on the admin account logs in on the normal login
page, with its own username, password and second factor — see
[Logging in](login.md).

An admin account that has lost its second factor cannot be reset this way.
Replacing `authentik_user.admin["a<member number>"]` recreates it without a
password or second factor. Until an admin account is set up, whoever is logged
in as its owner can set it up.

A policy changes the user halfway through the flow, and authentik skips a stage
whose policy fails. Every stage after the change therefore checks that the flow
is on the owner's admin account, and the password stage and later ones that this
account has a second factor.
