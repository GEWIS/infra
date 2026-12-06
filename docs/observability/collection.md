# Collection

Two Alloy releases, split to avoid counting everything three times:

| Release | Shape | Collects |
| --- | --- | --- |
| `alloy-logs` | DaemonSet | Pod logs, **node-local only** via a `spec.nodeName` field selector |
| `alloy-metrics` | Deployment, 1 replica | kubelet, cadvisor, node exporter, kube-state-metrics, annotated pods, and the OTLP receiver |

The field selector is load-bearing. `loki.source.kubernetes` tails through the
API server, not the node filesystem, so without it every DaemonSet pod would tail
every pod in the cluster and ship three copies of every line.

Metrics run from a single Deployment for the mirror-image reason: kubelet and
cadvisor are scraped directly on `:10250` across all nodes, and kube-state-metrics
is a singleton. Three collectors doing that would triple every series.

Log tenancy uses `loki.process` with `stage.tenant` reading a `tenant` label
computed during relabelling; the label is dropped afterwards, since the tenant
already partitions the data. Metric tenancy cannot work that way — Mimir takes
the tenant only from the request header — so there is one `prometheus.relabel`
plus one `prometheus.remote_write` per tenant. Alloy's `foreach` block would
collapse that repetition, but it is marked experimental and tenant isolation is
not the place for that.

`CBC` is the fallback: log lines from unmapped namespaces get `CBC`, and the CBC
metrics path drops anything whose `namespace` label belongs to a tenant.

## API server histograms are dropped

The `apiserver` job keeps `_count` and `_sum` but drops every `_bucket` series of
`apiserver_*` and `etcd_*` metrics (`prometheus.relabel "apiserver"`). Three API
servers expose high-resolution histograms per resource and verb, about 110,000
series on their own, which together with everything else would exhaust Mimir's per-tenant
[active series limit](mimir.md) and make Mimir refuse every new series for `CBC`. Rates and
averages (`_sum / _count`) still work; percentiles for the API server and etcd do
not. To keep one histogram, exclude it from the regex.

## Pod Security, and why one namespace is privileged

Talos enforces the baseline standard, which forbids hostPath volumes. Exactly one
workload here needs them — the node exporter, reading `/proc` and `/sys` — so it
gets its own namespace, `node-exporter`, labelled
`pod-security.kubernetes.io/enforce: privileged`, in the same spirit as `dns`.

`observability` itself carries **no PSA label** and stays baseline. Labelling the
whole stack privileged to satisfy one DaemonSet would drop enforcement for Loki,
Mimir, Tempo and Grafana as well. Alloy needs no host access at all: pod logs come
from the API server, kubelet and cadvisor over HTTPS, everything else over the pod
network.
