# Authentication and authorization

GEWIS logs in through Keycloak backed by Active Directory. authentik runs next
to it at `sso.gewis.nl`, built to take over with radix — the website and
membership management — as the source of truth for people and groups. This
page describes both systems; the cluster-level integration points live in
[OpenBao](../cluster/openbao.md) and [Ingress](../cluster/traefik.md).

## Active Directory

m-accounts (`m12345@gewis.nl`) exist for active members — everyone in a
committee. radix creates them in the `GEWISWG` directory, which also holds the
committee and privilege groups; Keycloak verifies passwords against AD.
Several GEWIS applications bind to the directory over LDAP directly.

## Keycloak

GEWIS SSO at `https://auth.gewis.nl`, realm `GEWISWG`, with the admin console
on `auth-admin.gewis.nl`. `flux/50_apps/keycloak/` deploys a single Keycloak
instance in `keycloak-prod` against `mariadb01.db.gewis.nl/auth_prod` — only
one instance may ever run against that database, and the object names match
what the old cluster applied by hand so Flux adopts instead of recreating.

### OIDC clients

`terraform/50_keycloak-config` declares the clients: `oidc_clients` — `clio`,
`kite`, `music`, `grafana-prod` and `zot` — and `forward_auth_clients` for the
webhost admin routes. Each client gets a `groups` claim with the user's AD
group names, and its credentials go to OpenBao at `keycloak/<namespace>/<key>`.
Grafana is the exception: its client carries the `GRAFANA-*` client roles, and
a mapper puts the ones a user holds into a top-level `roles` claim that the
org mapping reads.

### Forward auth

Apps without their own login use the Traefik plugin `traefik-oidc-auth` in a
per-namespace Middleware, with one Keycloak client per app — see
[Ingress](../cluster/traefik.md#keycloak-protected-apps-use-the-traefik-oidc-auth-plugin).

## authentik

`https://sso.gewis.nl`. authentik holds no people yet: its only users are the
a-accounts — local admin accounts, today just `a10253` — and `akadmin`. It has
no connection to Active Directory; radix provisions people over SCIM once its
push exists. How a-accounts log in is in [Logging in](login.md).

`flux/50_apps/authentik/` deploys two Deployments — `authentik-server` and
`authentik-worker` — and nothing else. There is no Redis: authentik 2026.x
keeps its cache, channel layer and task queue in Postgres, the shared
CloudNativePG cluster; the chart's own Postgres subchart stays disabled. Two
Secrets configure it via `envFrom`: `authentik-db` from OpenBao and the
SealedSecret `authentik-auth`, whose bootstrap values are read exactly once —
they become `akadmin`'s password and API token, and the token is what
`terraform/50_authentik-config` authenticates with. Media (icons, flow
backgrounds) is served from an `emptyDir` with the file backend.

`terraform/50_authentik-config` is the only writer of authentik's
configuration — see [Applications](applications.md) for its layout and
[Groups](groups.md) for the naming of every group. `cbcadmin` holds the
`viewer` role: the admin interface, read-only. Changes go through OpenTofu;
`akadmin` is the break-glass superuser.
