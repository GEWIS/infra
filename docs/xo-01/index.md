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
resolver so it still resolves when the cluster is down.
`xo-server` serves HTTP on port 80 and HTTPS on port 443 with a Let's Encrypt
certificate issued through ACME DNS-01 against Cloudflare, covering both
`xoa.gewis.nl` and `xoa.net.gewis.nl`. The Cloudflare API token is
`cloudflare-dns-api-token` in `secrets/xo-01.yaml`; the ACME client waits for
record propagation instead of querying authoritative nameservers, which campus
blocks. Root logs in with an SSH
certificate signed by OpenBao, or with the shared break-glass key in
`nix/hosts/xo-01/break-glass.pub` when the CA is unreachable.

Remote NFS/CIFS mounts use `sudo` for `mount`, `umount` and `findmnt`; the
service user is allowed those three commands without a password. FUSE is
enabled for the VHD helpers, with `libvhdi` from `xo-nixpkg`. Ports 80 and 443
are open in the host firewall.

See [Applying](applying.md) for first-time setup.
