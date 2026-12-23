# Applying

1. The host age key is generated with `age-keygen -pq=false -o xo-01-age.key`
   (classic X25519; sops does not accept the post-quantum default). Its public
   half is `xo-01` in `nix/recipients.nix`, and `.envrc.local` exports the
   private key as `TF_VAR_host_age_key` for `terraform/10_xo-01`. Regenerate
   `.sops.yaml` with `nix run .#sops-config` after changing recipients.
2. A reusable NetBird setup key with *Allow extra DNS labels* enabled is stored
   as `netbird-setupkey` in `secrets/xo-01.yaml`, and a Cloudflare API token
   with `Zone:Read` and `DNS:Edit` on `gewis.nl` is stored as
   `cloudflare-dns-api-token` for ACME DNS-01 certificate issuance. If Cloudflare
   client IP filtering is enabled on the token, allow the host's public egress
   address.
3. The VM takes a `10.82.50.0/24` DHCP lease. Its MAC is fixed by Terraform and
   the host uses `dhcpV4Config.ClientIdentifier = "mac"`, so the lease is stable
   across reinstalls. After it boots, make that lease static on the MikroTik and
   add a Cloudflare DNS-only A record `xoa.net.gewis.nl` pointing at the address.
   The name is intentionally outside the cluster resolver so it still works when
   the cluster is down.
4. `terraform/60_netbird-config` lists `xo-01` among its peers and publishes
   `xoa.gewis.nl` as a CNAME to `xo.net.nb.gewis.nl`; apply that root after this
   host has enrolled in the mesh.

Then apply the VM root:

```sh
cd terraform/10_xo-01
tofu init
tofu plan
tofu apply
```

Create takes about three minutes: cloud-init installs the Xen guest agent and
reboots, tofu discovers the address from `expected_ip_cidr`, and nixos-anywhere
installs NixOS and reboots into it. NetBird peers use `https://xoa.gewis.nl`;
clients on the LAN or router VPN use `https://xoa.net.gewis.nl`, resolved
through Cloudflare.
Replacing the VM after changing `disko.nix` or cloud-init is the same `-replace`
as for [s3-01](../s3-01/applying.md).
