# xo-01

A Xen Orchestra VM on XCP-ng, built from the upstream
`vatesfr/xen-orchestra` sources through the `xo-nixpkg` flake input. OpenTofu
creates the VM and nixos-anywhere installs NixOS. `nix/hosts/xo-01/xen-orchestra.nix`
runs `xo-server` as the unprivileged `xo` user on TCP 80, with a local Redis
instance on `/run/redis-xo/redis.sock`.

The VM is pinned to `gewisvhost4.win.tue.nl` with both disks in its
`Local storage` SR. The package is the `stable` channel from `xo-nixpkg`. XO 6
is served at `/`, XO 5 at `/v5`, and XO 6 also at `/v6`; the server
configuration is generated from Nix and passed with `--nix-generation-config`.
The data disk `/dev/xvdb`
is mounted at `/var/lib/xo-server`, which holds `datadir`, cache and temporary
files. Redis persists to `/var/lib/redis-xo`.

The host joins the mesh with `dnsLabel = "xo"`. NetBird peers resolve
`xoa.gewis.nl` to it through the private CNAME in
`terraform/60_netbird-config/dns.tf`; public DNS keeps the old Traefik route
until cutover. The LAN/VPN breakglass name `xoa.net.gewis.nl` is a Cloudflare
A record for the host's DHCP-reserved address, deliberately outside the cluster
resolver so it still resolves when the cluster is down. Terraform fixes the MAC
at `00:16:3e:5e:a1:02`; the MikroTik reserves a `10.82.50.0/24` lease for it and
the host identifies by MAC (`dhcpV4Config.ClientIdentifier = "mac"`).
NetBird peers use `https://xoa.gewis.nl`; LAN and router-VPN clients use
`https://xoa.net.gewis.nl`.

`secrets/xo-01.yaml` is owned by the `xo-01` age recipient in
`nix/recipients.nix` and holds the reusable NetBird setup key with extra DNS
labels allowed and the Cloudflare API token with `Zone:Read` and `DNS:Edit` on
`gewis.nl`; if the token enables client IP filtering, the host's public egress
address must be allowed. The private age key is held outside the repository and
supplied to Terraform as `TF_VAR_host_age_key`.

`xo-server` serves HTTP on port 80 and HTTPS on port 443 with a Let's Encrypt
certificate issued through ACME DNS-01 against Cloudflare, covering both
`xoa.gewis.nl` and `xoa.net.gewis.nl`. The ACME client waits for record
propagation instead of querying authoritative nameservers, which campus blocks.
Root logs in with an SSH certificate signed by OpenBao, or with the shared
break-glass key in `nix/hosts/xo-01/break-glass.pub` when the CA is unreachable.

Remote NFS/CIFS mounts use `sudo` for `mount`, `umount` and `findmnt`; the
service user is allowed those three commands without a password. FUSE is
enabled for the VHD helpers, with `libvhdi` from `xo-nixpkg`. Ports 80 and 443
are open in the host firewall.
