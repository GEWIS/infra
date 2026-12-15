resource "kubectl_manifest" "from_nodes" {
  yaml_body = yamlencode({
    apiVersion = "cilium.io/v2"
    kind       = "CiliumClusterwideNetworkPolicy"
    metadata   = { name = "from-nodes" }
    spec = {
      endpointSelector  = {}
      enableDefaultDeny = { ingress = false }
      ingress           = [{ fromEntities = ["remote-node", "kube-apiserver"] }]
    }
  })

  depends_on = [helm_release.cilium]
}