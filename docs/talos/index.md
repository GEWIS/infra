# talos

A three-node Talos Linux Kubernetes cluster on XCP-ng, one node per physical
host. OpenTofu creates the VMs and hands each one its machine configuration over
the Talos API; there is no SSH and no nixos-anywhere here.

## How it fits together

Talos lives in its own OpenTofu root, `terraform/10_talos-hosts/`, with its own state
(`talos/terraform.tfstate`) and its own secret. It shares only the `xcpng-vm`
module with `s3-01`. The two roots reference nothing of each other's: the
cluster reaches SeaweedFS as an ordinary S3 client over the network, never through
tofu. Splitting them means a Talos apply cannot touch `s3-01`, and a Talos plan
skips `s3-01`'s three-minute closure build.

`s3-01` and `talos` both encrypt their state the same way, in the same bucket,
under the same passphrase from `secrets/tofu.yaml`. Each root is a separate
`tofu init`.

## Known follow-ups

The cluster is bootstrapped and healthy: three control-plane nodes `Ready`,
etcd/apid/kubelet green, and `talosctl health` passes. Cilium, Flux, Longhorn,
cert-manager, external-dns and OpenBao are installed and running, and
`https://openbao.gewis.nl` serves a trusted certificate. What remains:

- **The imported VDI is labelled `talos-1.13.8-nocloud-disk`.** Purely cosmetic;
  rename it in XO if the generic label bothers you.
