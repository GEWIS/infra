# Logging in

`terraform/50_authentik-config/flows.tf` declares the brand for `sso.gewis.nl`
and the flows for logging in and for a forgotten password; `admin-password.tf`
declares the one for [admin accounts](admins.md#setting-the-password). Nothing
in them depends on authentik's default flows except the user settings page.

## Names people log in with

| Account | Username | `email` | `upn` attribute |
| --- | --- | --- | --- |
| member | `m10253` | `m10253@gewis.nl` | the personal address |
| admin account | `a10253` | `a10253@gewis.nl`, not a mailbox | none |

Every identification stage accepts all three, in upper or lower case. An admin
account shares none of them with its owner, so a name always means one of the
two. `email` is what applications receive; the personal address stays inside
authentik. When radix has the same personal address for two members, that
address reaches only one of them, and the other logs in with the username or
the `gewis.nl` address.

## The login flow

`gewis-authentication` asks for the name and password on one screen, then for a
second factor — TOTP, WebAuthn or a static recovery code — and logs the user
in. A user without a second factor sets one up there and then: the flow does
not let anyone in on a password alone. The password stage checks authentik's
own passwords and app passwords; there is no directory behind it.

## Forgot password

**Forgot password?** on the login page opens `gewis-forgot-password`, which is
also how a member sets a first password. It mails a link to the member's
personal address, because the `gewis.nl` mailbox itself is behind this login
and exists only for active members. The link leads to the second factor, a new
password of at least 12 characters that is not easy to guess, and the login.
The second factor comes before the password is written, so whoever controls the
mailbox still cannot change the password of an account that has one.

An account without a personal address is refused with a message, and so is
every admin account. An unknown name sends nothing and looks the same as a sent
mail. authentik skips a stage whose policy fails, so every stage after the mail
checks for itself that the link was followed.

## Emergency access

Nobody holds a standing superuser credential. With cluster-admin,

```sh
kubectl -n authentik exec deploy/authentik-worker -- ak create_recovery_key 1 akadmin
```

prints a one-time link, valid for a minute, that logs in as `akadmin`.
