# Network policies

Every namespace admits connections only from itself, plus the peers listed
here. Egress is not restricted. The policies are Cilium's
`CiliumNetworkPolicy` (CNP) and `CiliumClusterwideNetworkPolicy` (CCNP).

## What every pod admits

Three CCNPs select every pod with `enableDefaultDeny: {ingress: false}`, so they
only add allowances:

| CCNP | Admits from | Lives in |
| --- | --- | --- |
| `from-nodes` | `remote-node` and `kube-apiserver`: webhooks, the apiserver proxy, NFS mounts of Longhorn share-managers, LoadBalancer traffic SNATed by another node | `terraform/20_talos-bootstrap/network-policy.tf` |
| `from-traefik` | the Traefik pods | `flux/20_controllers/traefik/network-policy.yaml` |
| `from-alloy-metrics` | the `alloy-metrics` pod, any port | `flux/50_apps/observability/network-policy.yaml` |

`from-nodes` is in OpenTofu because it must exist before any Flux layer isolates
a namespace. Traffic from the local node is always allowed by Cilium.

## Per namespace

The Kyverno [`namespace-isolation`](kyverno.md) policy creates a CNP named
`namespace-isolation` in every namespace except `flux-system` and `kite`. It
admits the namespace itself, which also turns on ingress default-deny for its
pods. `flux-system` uses Flux's own NetworkPolicies. `kite` has its own
`namespace-isolation` that leaves `kite-prometheus` out (see [Kite](kite.md)).

Namespaces that admit more have a `namespace-extra` CNP next to their other
manifests:

| Namespace | Extra rules |
| --- | --- |
| `traefik` | 8000, 8443 and 8444/TCP from `cluster` and `world` |
| `kube-system` | 53/UDP and 53/TCP from `cluster` |
| `dns` | 53/UDP and 53/TCP from `cluster` and `world` |
| `netbird` | 3478/UDP from `world` |
| `postgres` | 5432/TCP from `cluster` and `world`; any port from `cnpg-system` |
| `mariadb` | 3306/TCP from `cluster` and `world`; any port from `mariadb-operator` |
| `openbao` | 8200/TCP from the `external-secrets` and `niks3` server pods |

In `observability`, `alloy-otlp` admits 4317 and 4318/TCP from `cluster` to
`alloy-metrics`, and `mimir-from-kite` admits 8080/TCP from `kite-prometheus` to
Mimir.

## Audit mode

Cilium runs with `policyAuditMode = true` and a static Hubble exporter that
writes every `AUDIT` verdict to `/var/run/cilium/hubble/events.log` on each
agent. Nothing is dropped. Read the log with:

```sh
kubectl -n kube-system exec <cilium pod> -c cilium-agent -- sh -c 'cat /var/run/cilium/hubble/events.log*'
```

Live, per agent:

```sh
kubectl -n kube-system exec ds/cilium -c cilium-agent -- hubble observe --verdict AUDIT --type policy-verdict --follow
```

The log is on tmpfs, so a node reboot loses it.

## Adding a peer

Add a rule to the destination namespace's `namespace-extra`. A NetBird
`NetworkResource` routed through the `k8s-cluster` [router](netbird.md) reaches
its target from the `netbird-operator` router pods, so the target namespace
needs a rule for them.
