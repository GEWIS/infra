# Applications

`terraform/50_authentik-config` owns everything inside authentik. Its data
lives in YAML next to the code — one file per application under `apps/`, and
the admin teams and a-accounts in `admins.yaml` — and the `.tf` files only
derive resources from it:

| File | Derives |
| --- | --- |
| `locals.tf` | the parsed apps, access groups and group memberships |
| `applications.tf` | one authentik application per app, and its access-group bindings |
| `oidc.tf` | OAuth2 providers, client secrets and each app's `entitlements` scope |
| `proxy.tf` | proxy providers and the `cbc` outpost |
| `credentials.tf` | client credentials in OpenBao for apps that run in the cluster |
| `groups.tf` | access, admin and organisational groups, a-accounts, the `viewer` role |
| `flows.tf` | the `sso.gewis.nl` brand and its login and recovery flows — see [Logging in](login.md) |
| `openbao.tf` | OpenBao's own OIDC auth method |

## One file per application

The file name is the slug, which is also the OIDC client ID and the
`<app>` part of its [access groups](groups.md).

```yaml
name: Longhorn                    # display name
type: proxy                       # oidc | proxy
url: https://longhorn.gewis.nl    # external host; also the launch URL
launch_url: …                     # optional, when the launch URL differs
access:                           # optional, <[scope-]level>: [member groups]
  admin: [cbcadmin-infra]
```

`oidc` apps also take `redirect_uris`, and `namespace` when the client runs in
the cluster; `proxy` apps take an optional `access_token_validity`.
`examples/` holds illustrative files for Grafana and mail in the same format;
nothing loads them.

Every `access` entry becomes the access group `access-<slug>-<grant>`, bound
to the application, so only members of one of the app's access groups get
in. An app without `access` admits any logged-in user, which is fine for the
read-only Hubble and Flux UIs — every synced user is an active member anyway.
Longhorn can delete volumes and backups, so it declares `admin`.

## OIDC clients

Each `oidc` app gets a confidential client whose `entitlements` claim lists
the user's access groups for that app only, inherited ones included; the
managed `profile` scope still emits `groups` with the user's direct groups,
but nothing grants permissions on it. With a `namespace`, the client ID,
secret and issuer go to OpenBao at `authentik/<namespace>/<slug>`, readable
through the Kubernetes auth role `authentik-<namespace>`.

## Proxy clients

Each `proxy` app gets a `forward_single` provider on the `cbc` outpost; the
routing side is
[ForwardAuth](../cluster/traefik.md#authentication-is-forwardauth-to-the-authentik-outpost).

## OpenBao login

`openbao.tf` writes `auth/oidc/config` with the `openbao` client's issuer and
secret, and owns the single role `authentik`. The role admits members of
`access-openbao-login` through `bound_claims` on the `entitlements` claim, and
the application's binding enforces the same membership first, so anyone else
is refused at authentik and never sees the app. Besides `default`, the role
grants only `ssh-sign-admin`, which signs
[SSH certificates](../ssh-certificates/index.md) and reads nothing. The
OpenBao provider's address is the `url` in `apps/openbao.yaml`.
