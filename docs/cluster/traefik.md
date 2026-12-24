# Ingress is Traefik

Traefik is the cluster's front door for HTTPS. It is a Flux controller in
`flux/20_controllers/traefik/`, and every public hostname is an `IngressRoute`
served by it.

## Reached on a LoadBalancer IP

Traefik's Service is a `LoadBalancer` pinned to **`10.82.50.10`** with the
`lbipam.cilium.io/ips` annotation. Cilium hands it out and answers ARP for it:

| Piece | Where |
| --- | --- |
| `l2announcements.enabled`, raised `k8sClientRateLimit` | Cilium values in `terraform/20_talos-bootstrap/main.tf` |
| `CiliumLoadBalancerIPPool` `default`, `10.82.50.10`–`50` | `terraform/20_talos-bootstrap/load-balancer.tf` |
| `CiliumL2AnnouncementPolicy` `default`, LoadBalancer IPs on every node | same file |

The pool and policy live in OpenTofu next to Cilium rather than in Flux. Flux
installs the Traefik chart and waits for it, and a `LoadBalancer` Service is not
ready until it has an address; a pool in a later Flux layer would never arrive,
because that layer waits for this one. The pool stays clear of router02, the
other low addresses and the old cluster's MetalLB pool (`.150`–`.199`), which stays in use until
that cluster is gone.

Every announced IP holds a Kubernetes lease that its node renews every few
seconds, which is what the raised client rate limit is for. Which node holds it,
and how the router reaches it, is in [Ingress](../talos/ingress.md).

`rollOutCiliumPods` and `operator.rollOutPods` are on, so a change to the Cilium
values restarts the agents and the operator. Cilium reads `cilium-config` only at
startup; without them a values change such as enabling L2 announcements lands in
the ConfigMap and does nothing until the pods are restarted by hand.

Traefik is a DaemonSet with `externalTrafficPolicy: Local`, so the client address
survives into Traefik. With `Local`, Cilium only announces from a node that runs a
Traefik pod; the DaemonSet puts one on every node, so any node can take over the
IP when another dies.

router02 forwards public `:443` to this address — see
[Ingress](../talos/ingress.md#router02-forwards-public-443-here).

## Client addresses

| Setting on `websecure` | Trusts | Why |
| --- | --- | --- |
| `forwardedHeaders.trustedIPs` | `131.155.10.134`, `.135` (TU/e WAF), `145.116.44.49`, `145.116.47.68` (Geproxy) | proxies that terminate TLS in front of router02; their `X-Forwarded-For` is kept |

A connection from anywhere else is taken as the client itself, and any
`X-Forwarded-For` it sends is replaced.

`transport.respondingTimeouts.readTimeout: 0` lifts the default 60 s cap on
reading a request, which would otherwise cut off large uploads.

### `X-Real-Ip` comes from our own plugin

Traefik sets `X-Real-Ip` to the connecting address, and keeps whatever a trusted
proxy sends. The TU/e WAF appends the client to an `X-Forwarded-For` the client
may already have filled in, and passes a client's own `X-Real-Ip` through, so
neither header is trustworthy as received. The published plugins that rewrite it
pick the leftmost `X-Forwarded-For` entry, which the client controls.

The `real-ip` plugin in `flux/20_controllers/traefik/real-ip/` always overwrites
`X-Real-Ip`. If the connecting address is not a trusted proxy, that address is
the client. Otherwise it walks `X-Forwarded-For` from the right and takes the
first address that is not a trusted proxy; an unparsable entry, or a chain of
only trusted proxies, falls back to the connecting address. Its trusted list is
the Middleware `traefik/real-ip` in `flux/30_config/traefik/`, and must match
`forwardedHeaders.trustedIPs`. `websecure` applies it to every route through
`http.middlewares`, so no route has to name it; if it fails to load, every
route on `websecure` fails with it. On a cold build that is the state between the
`controllers` and `config` layers, since the Middleware arrives with `config`.
Nothing `config` needs goes through Traefik. The `openbao` layer depends only on
`controllers`, so `openbao.gewis.nl` can be refused until `config` is applied;
everything that uses OpenBao in the cluster talks to `openbao-active` directly.

Traefik runs it as a local plugin: a kustomization in that directory turns the
source into the ConfigMap `traefik-real-ip`, which the HelmRelease mounts under
`/plugins-local/src/github.com/gewis/traefik-real-ip`. Traefik loads plugins only
at startup, so a change to the source needs
`kubectl -n traefik rollout restart ds/traefik`. Run the tests in that directory
with `go test ./...`, and under Traefik's interpreter with `yaegi test .` from a
`GOPATH` layout.

## Error pages

Every response an application or backend produces passes through untouched:
an application's own error pages, maintenance pages and machine-readable API
bodies stay its own. The one error Traefik itself has to answer — the 404 for
a host no `IngressRoute` matches, which its internal fallback router would
otherwise answer with plain `404 page not found` — is styled: the
`IngressRoute error-pages-fallback` in `error-pages/catch-all.yaml`, with
`priority: 1` so it can only match requests no other router wanted, sends
them to the error-page nginx. It serves a full-bleed `#D40000` page (the
`$gewis-red` from [gewisweb](https://github.com/GEWIS/gewisweb)) with the
white GEWIS logo (`static.gewis.nl/logo/SVG/Full_Logo_White.svg`, its own
black background square stripped out, inlined as a data URI because the
browser fetches everything but the page body from the host that failed, so a
plain `logo.svg` reference would never reach it) and the line asking the
visitor to email `cbc@gewis.nl` if the error looks wrong. The status code
stays 404.

The page is served by nginx: Deployment and Service `error-pages` in the
`traefik` namespace from `flux/20_controllers/traefik/error-pages/`, two
unprivileged read-only-root replicas of `nginx:1.28-alpine` behind
`error-pages:8080`. Its ConfigMap (`traefik-error-pages-nginx`) holds the
`nginx.conf` and the page; a change to the ConfigMap needs
`kubectl -n traefik rollout restart deploy/error-pages`, since nginx reads its
configuration only at startup. The
unknown-SNI-terminates-on-the-default-`*.cbc.gewis.nl` part is unchanged.

## Routes are IngressRoutes

Every published service has an `IngressRoute` next to the workload it serves:
`flux/30_openbao/`, `flux/40_services/s3/`,
`flux/50_apps/authentik/`, `flux/50_apps/observability/grafana/`,
`flux/50_apps/hubble/`, `flux/50_apps/flux-web/`, `flux/50_apps/longhorn/`,
`flux/50_apps/netbird/`, `flux/50_apps/keycloak/` and `flux/50_apps/zot/`,
each in an `ingressroute.yaml`. Routes to hosts outside the cluster live in
`flux/50_apps/external-proxy/`, see [External proxy](external-proxy.md); S3 is the
exception, see [S3](s3.md). `web`
(`:80`) only redirects to HTTPS. The `traefik` IngressClass is the cluster
default, so a plain `Ingress` also lands here. The one published that way is
the chart-owned Ingress of [Sealed Secrets](sealed-secrets.md).

TLS comes from the default TLS store: `wildcard-cbc-gewis-nl-tls` in the
`traefik` namespace, issued by its own [`Certificate`](certificates.md). A route
needs only `tls: {}`.

Each public route is on the `websecure` entry point and carries
`external-dns.alpha.kubernetes.io/target: router02.net.gewis.nl`, the CNAME
target for its hostname — see [DNS](dns.md). Internal routes are on `internal`
and target `internal.net.gewis.nl`, see
[below](#internal-only-routes-use-the-internal-entrypoint).

`allowCrossNamespace` stays off: a route may only point at Services and
Middlewares in its own namespace, so an app namespace cannot publish another
namespace's Service.

`allowExternalNameServices` stays off as well, so a route cannot publish an
arbitrary host by name. Hosts outside the cluster are reached through a
selectorless Service with a hand-written `EndpointSlice` for their LAN address —
see [External proxy](external-proxy.md).

## Internal-only routes use the `internal` entrypoint

The `internal` entrypoint (container port `8444`) is exposed on its own
LoadBalancer Service, `traefik-internal`, pinned to **`10.82.50.16`**, through
the chart's `service.additionalServices` and the port's `expose` map; the main
Service does not carry it. router02 forwards nothing there, so a route on this
entrypoint is reachable only from the LAN, pods and NetBird. It is TLS-only,
serves the same default certificate, and has neither `websecure`'s middlewares
nor its fallback 404.

The Service carries `external-dns.alpha.kubernetes.io/hostname:
internal.net.gewis.nl`, so external-dns' `service` source gives that
name a public A record with the Service's LAN address. Internal routes are on
`entryPoints: [internal]` only and target that name, the way public ones target
router02, see [DNS](dns.md). The only internal route is the
[container registry](../registry/exposure.md)'s `registry.net.gewis.nl`, which
is a name in the default [certificate](certificates.md).

## Keycloak-protected apps use the `traefik-oidc-auth` plugin

The HelmRelease loads `traefik-oidc-auth` `v0.18.0` from the plugin catalog.
Apps that log in through Keycloak use it in a Middleware, with their own
client and an `oidc-secret` per namespace, see
[OIDC clients](../auth/index.md#oidc-clients). Traefik downloads plugins at
startup, so a version change restarts every pod in the DaemonSet.

## Authentication is ForwardAuth to the authentik outpost

A protected route uses a `forwardAuth` Middleware in its own namespace, pointing
at the `cbc` proxy outpost by its cluster address:

```yaml
forwardAuth:
  address: http://ak-outpost-cbc.authentik.svc.cluster.local:9000/outpost.goauthentik.io/auth/traefik
  trustForwardHeader: true
  authResponseHeaders: [X-authentik-username, X-authentik-groups, X-authentik-email]
```

The login callback, `/outpost.goauthentik.io/`, has to reach the outpost on every
protected host. One `IngressRoute` in the `authentik` namespace matches that path
on any host, with `priority: 10000` so it beats every app's `Host(...)` rule,
which Traefik would otherwise rank higher by rule length. A new protected app
needs only the Middleware on its route.

If the outpost is unreachable, the `forwardAuth` request fails and Traefik
refuses the request rather than serving it.

## The outpost publishes nothing itself

authentik's outpost controller would create its own routing objects for the
protected hosts: an `Ingress`, an `HTTPRoute` and a Traefik `Middleware`. The
`cbc` outpost disables all three with `kubernetes_disabled_components` in
`terraform/50_authentik-config/proxy.tf`, so it runs only its Deployment and
Service. The `Ingress` in particular would land on the default class and make
Traefik log errors about its TLS secret, which does not exist; the
`outpost-callback` route already covers those paths.

Disabling a component stops authentik from reconciling it; an object it already
created stays until it is deleted by hand.

The provider sends `config` as a whole, replacing what authentik stored, so
that block carries the outpost's complete configuration, not just the change.
