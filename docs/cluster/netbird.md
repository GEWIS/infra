# NetBird runs in the cluster

The NetBird control plane for `nb.gewis.nl` — management, signal, relay and STUN
in one `netbird-server` pod, the dashboard, and the reverse proxy behind
`print.gewis.nl` — is installed by `flux/50_apps/netbird/`. Every NetBird peer
(admins, s3-01, the service PCs) is enrolled with it.

## Routes

| Path on `nb.gewis.nl` | Backend |
| --- | --- |
| `/relay`, `/ws-proxy`, `/oauth2`, `/api` | `netbird-service:80` |
| `/signalexchange.SignalExchange`, `/management.ManagementService`, `/management.ProxyService` | `netbird-service:81`, `scheme: h2c` (gRPC) |
| everything else | `dashboard:80` |

`/oauth2` is NetBird's embedded identity provider; the dashboard logs in against
it. `nb.gewis.nl` is covered by the default `*.gewis.nl` certificate in Traefik's
TLS store. The routes carry no external-dns annotation: the record predates
external-dns and is not owned by it.

STUN is UDP 3478 on its own LoadBalancer IP, **`10.82.50.14`**. router02 forwards
public UDP 3478 there.

`print.gewis.nl` is a normal `IngressRoute` in `print.yaml`. Traefik terminates TLS
and logs the user in with Keycloak (client `print`, Middleware `print-oidc`). There
is no IP allowlist: the name is a CNAME to router02, which does not accept `:443`
from outside TU/e (see [Ingress](../talos/ingress.md#router02-forwards-public-443-here)),
so only campus clients get this far. Never put `print.gewis.nl` behind the TU/e WAF,
which would make it reachable from anywhere. Traefik then opens a new TLS connection
to the reverse proxy on `:8443`, sending SNI `print.gewis.nl` (ServersTransport
`print`). The proxy serves the `*.gewis.nl` certificate `netbird-reverse-proxy-tls`
and forwards to GEPRINT over the mesh. The NetBird service for `print.gewis.nl` has
**no authentication** configured in the dashboard; Keycloak in Traefik is the only
login. The CiliumNetworkPolicy `reverse-proxy` therefore lets only Traefik and the
Nextcloud pods in `nextcloud-test` and `nextcloud-prod` reach `:8443`, so no other pod can get past
Keycloak by connecting to the proxy directly. Probes on `:8080` and WireGuard over
UDP stay open.

NetBird also gives its peers private DNS records for the proxy's services, so a mesh
peer resolves `print.gewis.nl` to the proxy's NetBird address and reaches it over
WireGuard, past Traefik and Keycloak. The service in the dashboard therefore has
**Allowed CIDRs** set to the pod range `10.244.0.0/16`: Traefik and Nextcloud connect
from there, mesh peers do not and are refused.

Nextcloud is the deliberate exception: its `geprint` app pushes print jobs
server-to-server. Its pod maps `print.gewis.nl` to the Service `print-internal`
(fixed `10.96.0.80`, port 443 → 8443) with `hostAliases`, so it gets the same
certificate without Traefik or Keycloak. Only the network policy guards that path;
see [Printing from Nextcloud](../pcgewisinfo/index.md#printing-from-nextcloud).

GEPRINT has no authentication of its own. Anyone who can reach `pcgewisinfo:8080`
over the mesh some other way can print without logging in, so the NetBird policy
to that port must admit only the reverse proxy.

A new service behind the proxy needs its own `IngressRoute` the same way. A
wildcard route would capture every other `*.gewis.nl` host.

## State

| What | Where |
| --- | --- |
| Accounts, peers, policies | Postgres database `netbird` from `terraform/40_databases`, reached at `postgres.net.gewis.nl` with `sslmode=verify-full`; credentials via the `postgres` SecretStore |
| Server data directory | Longhorn volume `netbird-data`, bound by a static PV/PVC in `volume.yaml` with `persistentVolumeReclaimPolicy: Retain` |
| `config.yaml`, including the store encryption key | SealedSecret `netbird-config` |
| Reverse-proxy token | SealedSecret `netbird-reverse-proxy-token` |

The store encryption key in `config.yaml` encrypts fields in the database; the
database is unreadable without that exact key, so the two are only ever moved
together.

The PV names the Longhorn volume by `volumeHandle: netbird-data` rather than
letting a PVC provision one, so the volume can be restored from a backup under
that name and the pod picks it up; until it exists, the pod waits in
`ContainerCreating`.

Images are pinned (`netbird-server` and `reverse-proxy` `0.85.1`, dashboard
`v2.102.1`); the server migrates the database schema on startup, so a bump is a
one-way step.

## Operator and network router

`flux/20_controllers/netbird-operator/` installs the NetBird operator (chart
`0.10.0`) into `netbird-operator`, talking to `https://nb.gewis.nl` with the API
key in SealedSecret `netbird-mgmt-api-key` and registering as cluster `gewis`,
the Talos cluster name. It must differ from the previous cluster's operator,
which registers as `gewis-prod`: the name prefixes the networks and resources the
operator creates in NetBird, so two operators sharing it would manage each
other's objects. The ClusterProxy pods use `netbird-kubeapi-proxy` `v0.0.7`.
`flux/30_config/netbird-operator/` holds the `NetworkRouter` `k8s-cluster`,
which publishes resources under the NetBird DNS zone `k8s.gewis.nl`; that zone
must exist in NetBird before the router reconciles.

The router pod the operator creates runs its `netbird` container with
`privileged: true` and `NET_ADMIN`, `SYS_ADMIN`, `SYS_RESOURCE`. Talos enforces the
`baseline` Pod Security level by default, so the `netbird-operator` namespace is
labelled `pod-security.kubernetes.io/enforce: privileged`; without it the
Deployment's ReplicaSet is refused and no router pod appears.

The operator also registers a mutating webhook, `mpod-v1.netbird.io`, on every
pod create in every namespace. The chart default is `failurePolicy: Fail` with
one replica, so when the node holding that replica dropped off the network, no
pod could be created anywhere and nothing rescheduled onto the healthy nodes.
The release therefore runs two replicas pinned to different nodes and sets
`failurePolicy: Ignore`. No workload uses NetBird pod injection today; one that
does would start without it while the webhook is unreachable.
