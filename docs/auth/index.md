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

`terraform/50_keycloak-config` declares the clients: `oidc_clients` — `kite`,
`grafana`, `zot` for the [container registry](../registry/login.md) and
`libredb` for [LibreDB Studio](../cluster/libredb.md) — and
`forward_auth_clients` — `clio-prod`, `music-prod` and `print`. Each client gets a `groups` claim with the user's AD
group names, and its credentials go to OpenBao at `keycloak/<namespace>/<key>`.
Grafana is the exception: its client carries the `GRAFANA-*` client roles, and
a mapper puts the ones a user holds into a top-level `roles` claim that the
org mapping reads.

### Forward auth

Apps without their own login use the Traefik plugin `traefik-oidc-auth` in a
per-namespace Middleware, with one Keycloak client per app — see
[Ingress](../cluster/traefik.md#keycloak-protected-apps-use-the-traefik-oidc-auth-plugin).

## authentik

`https://sso.gewis.nl`. People and their groups arrive from radix over
SCIM — see [Radix](radix.md); authentik has no connection to Active Directory.
Its only local users are the [admin accounts](admins.md) (the
a-accounts), the service account `terraform`, and `akadmin`. How they log in is
in [Logging in](login.md).

`flux/50_apps/authentik/` deploys two Deployments — `authentik-server` and
`authentik-worker` — and nothing else. There is no Redis: authentik 2026.x
keeps its cache, channel layer and task queue in Postgres, the shared
CloudNativePG cluster; the chart's own Postgres subchart stays disabled. Media
(icons, flow backgrounds) is served from an `emptyDir` with the file backend.
Three Secrets configure both Deployments through `global.envFrom`:

| Secret | Source | Carries |
| --- | --- | --- |
| `authentik-db` | ExternalSecret ← OpenBao | the database connection |
| `authentik-auth` | SealedSecret | `AUTHENTIK_SECRET_KEY` |
| `authentik-email` | SealedSecret | the SMTP settings, `AUTHENTIK_EMAIL__*` |

## OpenTofu logs in as `terraform`

`terraform/50_authentik-config` is the only writer of authentik's
configuration — see [Applications](applications.md) for its layout and
[Groups](groups.md) for the naming of every group. It authenticates as the
service account `terraform` in a superuser group, with an API token, all
created by a blueprint.

The token and the blueprint live in one Secret, `authentik-terraform`, rendered
by the ExternalSecret in `flux/50_apps/authentik/terraform-token.yaml`. Its
External Secrets `Password` generator runs once (`refreshPolicy: CreatedOnce`),
and nobody types or sees the value. The Secret holds it twice: as
`AUTHENTIK_TERRAFORM_TOKEN`, which the root's `.envrc` reads with `kubectl`, and
inside `terraform.yaml`, the blueprint the HelmRelease mounts through
`blueprints.secrets`. A new value changes the blueprint file, and authentik
applies a blueprint whenever its file changes, so recreating the Secret rotates
the token without anything else.

The blueprint also deletes `authentik-bootstrap-token`. No bootstrap password
or token is configured, so `akadmin` exists without a usable password; it is
only reachable through the emergency path in [Logging in](login.md).
