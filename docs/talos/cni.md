# The cluster has no CNI until you install one

`cluster.network.cni.name = none` and `cluster.proxy.disabled = true`: Talos
ships neither Flannel nor kube-proxy here. After bootstrap the nodes stay
`NotReady` until Cilium is installed, which is a Helm/Flux concern, not tofu.
Cilium replaces kube-proxy and reaches the API through KubePrism on
`localhost:7445`. On Talos its values must set `ipam.mode=kubernetes`,
`cgroup.autoMount.enabled=false`, `cgroup.hostRoot=/sys/fs/cgroup`, drop the
`SYS_MODULE` capability, and `kubeProxyReplacement=true` with
`k8sServiceHost=localhost`, `k8sServicePort=7445`.

Pod-to-pod traffic is encrypted with **WireGuard** (`encryption.enabled=true`,
`encryption.type=wireguard`). Talos ships WireGuard in-kernel and the agent
already holds `NET_ADMIN`, so this needs no extra capability or kernel module.

The same release also announces LoadBalancer IPs over L2
(`l2announcements.enabled=true`), which is how Traefik's address reaches the LAN —
see [Ingress](ingress.md).

The same values also carry `policyAuditMode = true` and the static Hubble
exporter that writes audit flows to disk, and `network-policy.tf` holds the
`from-nodes` policy; see [network policies](../cluster/network-policies.md).
