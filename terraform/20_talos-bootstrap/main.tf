locals {
  cilium_values = {
    ipam                 = { mode = "kubernetes" }
    kubeProxyReplacement = true
    k8sServiceHost       = "localhost"
    k8sServicePort       = 7445

    policyAuditMode = true

    ipv4 = { enabled = true }

    encryption = {
      enabled = true
      type    = "wireguard"
    }

    cgroup = {
      autoMount = { enabled = false }
      hostRoot  = "/sys/fs/cgroup"
    }

    rollOutCiliumPods = true
    operator          = { rollOutPods = true }

    prometheus = { enabled = true }

    l2announcements = { enabled = true }

    k8sClientRateLimit = {
      qps   = 30
      burst = 60
    }

    hubble = {
      relay = { enabled = true }
      ui    = { enabled = true }
      export = {
        static = {
          enabled   = true
          allowList = [jsonencode({ verdict = ["AUDIT"] })]
        }
      }
    }

    securityContext = {
      capabilities = {
        ciliumAgent = [
          "CHOWN",
          "KILL",
          "NET_ADMIN",
          "NET_RAW",
          "IPC_LOCK",
          "SYS_ADMIN",
          "SYS_RESOURCE",
          "DAC_OVERRIDE",
          "FOWNER",
          "SETGID",
          "SETUID",
        ]
        cleanCiliumState = [
          "NET_ADMIN",
          "SYS_ADMIN",
          "SYS_RESOURCE",
        ]
      }
    }
  }
}

resource "helm_release" "cilium" {
  name       = "cilium"
  repository = "https://helm.cilium.io/"
  chart      = "cilium"
  version    = "1.20.2"
  namespace  = "kube-system"

  values = [yamlencode(local.cilium_values)]
}
