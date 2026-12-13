# Logging in

`terraform/50_authentik-config/flows.tf` declares the brand for `sso.gewis.nl`
and the two flows it uses. Nothing in them depends on authentik's default
flows except the user settings page.

## The login flow

`gewis-authentication` asks for the username and password, then for a second
factor — TOTP, WebAuthn or a static recovery code — and logs the user in. A
user without a second factor sets one up there and then: the flow does not
let anyone in on a password alone. The password stage checks authentik's own
passwords and app passwords; there is no directory behind it.

## a-accounts set their password through a recovery link

Terraform creates a-accounts without a password. `akadmin` issues a recovery
link for the account from the admin interface, and the account's owner opens
it: `gewis-recovery` asks for a new password of at least 12 characters that is
not easy to guess, stores it, asks for the second factor (setting one up if
there is none) and logs in. A lost password or device goes the same way, and a
recovery link never skips an existing second factor.

## Break-glass is `akadmin`

`akadmin` is the only superuser and the only account that writes outside
OpenTofu. Its password and API token are the bootstrap values in the
`authentik-auth` SealedSecret, so anyone who can read that Secret in the
`authentik` namespace holds full control of authentik. a-accounts get the
read-only `viewer` role through `cbcadmin`.
