# Applications

`terraform/50_authentik-config` owns everything inside authentik. Its data
lives in YAML next to the code — one file per application under
`apps/<group>/`, and the admin accounts in `admins.yaml` —
and the `.tf` files only derive resources from it:

| File | Derives |
| --- | --- |
| `locals.tf` | the parsed apps, access groups and group memberships |
| `applications.tf` | one authentik application per app, and its access-group bindings |
| `oidc.tf` | OAuth2 providers, client secrets and each app's `entitlements` scope |
| `proxy.tf` | proxy providers and the `cbc` outpost |
| `credentials.tf` | client credentials in OpenBao for apps that run in the cluster |
| `groups.tf` | access groups, the parent links of radix groups, the `viewer` role |
| `admins.tf` | admin accounts and their groups — see [Admin accounts](admins.md) |
| `admin-password.tf` | the flow and tile that set an admin account's password — see [Admin accounts](admins.md#setting-the-password) |
| `scim.tf` | the SCIM source radix pushes to — see [Radix](radix.md) |
| `flows.tf` | the brand, its login and forgot-password flows — see [Logging in](login.md) |
| `openbao.tf` | OpenBao's own OIDC auth method |

The root is applied by hand from its directory, whose `.envrc` exports the
`terraform` token and an OpenBao login — see [OpenTofu logs in as
`terraform`](index.md#opentofu-logs-in-as-terraform). Membership changes radix
pushes reach admin accounts and admin groups on the next apply.

## One file per application

Applications are grouped by who runs them: `apps/cbc/`, `apps/abc/`,
`apps/gehack/`. The directory and the file name together form the slug —
`apps/cbc/openbao.yaml` is `cbc-openbao` — which is also the OIDC client ID and
the `<app>` part of its [access groups](groups.md). Two Grafanas, one for CBC
and one for GEHACK, are `cbc-grafana` and `gehack-grafana`. The directory says
who runs the app, not who may use it: a CBC app can grant access to ABC groups.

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
read-only Hubble and Flux UIs. Longhorn can delete volumes and backups, so it
declares `admin`. The plan fails when a slug is not lowercase words joined by
dashes, when two files produce the same slug, or when two apps produce the
same access-group name.

## OIDC clients

Each `oidc` app gets a confidential client whose `entitlements` claim lists
exactly the user's access groups of that app, inherited ones included; the
managed `profile` scope still emits `groups` with the user's direct groups,
but nothing grants permissions on it. With a `namespace`, the client ID,
secret and issuer go to OpenBao at `authentik/<namespace>/<slug>`, readable
through the Kubernetes auth role `authentik-<namespace>`.

## Proxy clients

Each `proxy` app gets a `forward_single` provider on the `cbc` outpost; the
routing side is
[ForwardAuth](../cluster/traefik.md#authentication-is-forwardauth-to-the-authentik-outpost).

## OpenBao login

`openbao.tf` writes `auth/oidc/config` with the `cbc-openbao` client's issuer
and secret, and owns the single role `authentik`. The role admits members of
`access-cbc-openbao-login` through `bound_claims` on the `entitlements` claim,
and the application's binding enforces the same membership first, so anyone
else is refused at authentik and never sees the app. Besides `default`, the
role grants only `ssh-sign-admin`, which signs
[SSH certificates](../ssh-certificates/index.md) and reads nothing. OpenTofu
reaches OpenBao at the `url` in `apps/cbc/openbao.yaml`, unless `bao_address`
says otherwise.
