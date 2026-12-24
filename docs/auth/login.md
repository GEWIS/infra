# Logging in

`terraform/50_authentik-config/flows.tf` declares the brand for `sso.gewis.nl`
and the three flows it uses. Nothing in them depends on authentik's default
flows except the user settings page.

## Users are found by username only

Linked accounts share their owner's email address, so a lookup by address could
land on either account. Every identification stage is an entry in
`identification_stages`, and a precondition on that one resource fails the plan
when `user_fields` includes `email`.

## The login flow

`gewis-authentication` asks for the username and password, then for a second
factor — TOTP, WebAuthn or a static recovery code — and logs the user in. A
user without a second factor sets one up there and then: the flow does not
let anyone in on a password alone. The password stage checks authentik's own
passwords and app passwords; there is no directory behind it.

## Setting a password

Linked accounts start without a password. Their invitation email links to
`gewis-recovery`, the brand's recovery flow: it asks for the second factor
first (setting one up if there is none), then for a new password of at least
12 characters that is not easy to guess, stores it and logs in.

**Forgot password?** on the login page opens `gewis-forgot-password`: it asks
for the username, mails a link to that account's address, and continues with
the same second factor, new password and login. An unknown username sends
nothing. Both flows ask for the second factor before the password is written,
so whoever controls the mailbox still cannot change the password of an account
that has one.

## Emergency access

Nobody holds a standing superuser credential. With cluster-admin,

```sh
kubectl -n authentik exec deploy/authentik-worker -- ak create_recovery_key 1 akadmin
```

prints a one-time link, valid for a minute, that logs in as `akadmin`.
