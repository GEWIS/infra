# Network policies

Every namespace admits connections only from itself, plus the peers listed
here. Egress stays open: DNS, the apiserver, the internet and the LAN are not
restricted. The mechanism is Cilium's `CiliumNetworkPolicy` (CNP) and
`CiliumClusterwideNetworkPolicy` (CCNP).

## What every pod admits

Three CCNPs, each with `endpointSelector: {}` and `enableDefaultDeny:
{ingress: false}`, so they never isolate anything on their own — they only add
allowances:

| CCNP | Admits from | Lives in |
| --- | --- | --- |
| `from-nodes` | entities `remote-node` and `kube-apiserver`: webhooks and the apiserver proxy from any control-plane node, NFS mounts of Longhorn share-managers, LoadBalancer traffic SNATed by another node | `terraform/20_talos-bootstrap/network-policy.tf` |
| `from-traefik` | pods labelled `app.kubernetes.io/name: traefik` in `traefik` | `flux/20_controllers/traefik/network-policy.yaml` |
| `from-alloy-metrics` | the `alloy-metrics` pod in `observability`, any port (scrape ports come from pod annotations) | `flux/50_apps/observability/network-policy.yaml` |

`from-nodes` lives in OpenTofu, next to Cilium itself, because it must exist
before the first Flux layer isolates anything: in Flux, `controllers` would
isolate cert-manager's webhook before a later layer could admit the apiserver,
and the layer's `wait: true` would deadlock. Traffic from the local node is
always allowed by Cilium.

## Per namespace

Every platform namespace carries a CNP named `namespace-isolation` that selects
every pod in it. Its first ingress rule admits the namespace itself
(`fromEndpoints: [{}]`), and being an ingress rule it turns on ingress
default-deny for every pod it selects. Each `network-policy.yaml` reconciles in
the [layer](layers.md) that holds its namespace.

Namespaces with extra rules:

| Namespace | Extra rules |
| --- | --- |
| `traefik` | 8000, 8443 and 8444/TCP from `cluster` and `world` |
| `kube-system` | 53/UDP and 53/TCP from `cluster` |
| `dns` | 53/UDP and 53/TCP from `cluster` and `world` |
| `netbird` | 3478/UDP from `world` |
| `postgres` | 5432/TCP from `cluster` and `world`; any port from `cnpg-system` |
| `mariadb` | 3306/TCP from `cluster` and `world`; any port from `mariadb-operator` |
| `openbao` | 8200/TCP from the `external-secrets` and the `niks3` server pods |
| `observability` | `alloy-metrics` admits 4317 and 4318/TCP from `cluster` (`alloy-otlp`); `mimir` admits 8080/TCP from `kite-prometheus` (`mimir-from-kite`) |

Shared services take their port from `cluster` and `world` because their
LoadBalancers already expose them to the LAN. The `kite` namespace policy leaves
`kite-prometheus` out of its selector, so the stricter CNP in
`flux/50_apps/kite/prometheus-proxy.yaml` stays the only namespace rule for
that pod (see [Kite](kite.md)).

The remaining namespaces — `sealed-secrets`, `cert-manager`, `cnpg-system`,
`external-dns`, `external-secrets`, `longhorn-system`, `mariadb-operator`,
`netbird-operator`, `node-exporter`, `authentik`, `keycloak-prod`, `niks3` and
`zot` — admit their own namespace only.

## App namespaces

`k8s-apps` gives every app namespace the same `namespace-isolation` policy
through its `components/namespace-isolation` component, wired into
`components/app-namespace` and into `CBC/restreamer`, which does not use the
component. Traefik, Alloy and the nodes are admitted everywhere by the CCNPs
above. An app's own repository may add NetworkPolicies to admit more; it cannot
remove the policy.

## flux-system

`flux-system` is not isolated here: the `FluxInstance` applies Flux's own
NetworkPolicies (`networkPolicy: true`).

## Audit mode

Cilium runs with `policyAuditMode = true` and a static Hubble exporter that
writes every `AUDIT` verdict to `/var/run/cilium/hubble/events.log` on each
agent. Audit mode evaluates policies and logs would-be drops without dropping
anything. Read the log with:

```sh
kubectl -n kube-system exec <cilium pod> -c cilium-agent -- sh -c 'cat /var/run/cilium/hubble/events.log*'
```

or watch live on each agent:

```sh
kubectl -n kube-system exec ds/cilium -c cilium-agent -- hubble observe --verdict AUDIT --type policy-verdict --follow
kubectl -n kube-system exec ds/cilium -c cilium-agent -- hubble observe --verdict DROPPED --type policy-verdict --follow
```

The files live under `/var/run`, which is tmpfs on Talos: a node reboot loses
them.

## Adding a peer

A connection another namespace needs is a rule in the destination namespace's
`namespace-isolation` policy. A NetBird `NetworkResource` routed through the
`k8s-cluster` [router](netbird.md) reaches its target from the
`netbird-operator` router pods, so the target namespace needs a rule for them.