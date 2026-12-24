# pcgewisinfo

The info-screen kiosk. It also serves DHCP and printing for the small LAN behind
it. Installed as described in [Installing](../service-pc/install.md); updated
automatically by comin.

It stays on at night; the browser and `geprint` are restarted at 04:30. See
[Nightly restart](../service-pc/options.md#nightly-restart).

## Monitoring

The Zabbix agent answers checks over the NetBird mesh only.
See [Zabbix agent](../zabbix-agent.md).

## Accounts

| User | Purpose |
| --- | --- |
| `gewis` | uid 1000, no password, runs the desktop session. Created by the [service-PC module](../service-pc/index.md) |
| `cbc` | Administrator, in `wheel`, password from the `cbcPassword` secret. Created by `gewis.admin` |

`wheelNeedsPassword` is off.

`gewis` has no password at all. GDM's autologin never consults `pam_unix` for
authentication, so logging the session in does not need one, and an empty
password would leave the account open to anyone reaching a TTY.

sshd allows password authentication for `cbc` and refuses root outright. It is
**not** opened globally: port 22 is allowed on the booth LAN interface and on
the NetBird mesh, nowhere else. The ed25519 host key is persisted, so the key
a client has pinned stays valid across reboots.

## Network

| Interface | Role |
| --- | --- |
| `enp0s31f6` | Uplink, DHCP client |
| `enp1s0` | Booth LAN, static `10.0.0.1/24`; a cascaded switch carries the docking stations |

dnsmasq serves DHCP on `enp1s0` only (`bind-interfaces`, with the uplink
explicitly excluded), handing out `10.0.0.100–200`. The two printers hold
infinite static leases by MAC: `10.0.0.10` and `10.0.0.11`.

Docking stations sit on this LAN too, behind a second switch cascaded from
`enp1s0`. [Dock presence](../dock-presence.md) watches the same network in
shared mode: dnsmasq stays the only DHCP server and sends no gateway or DNS
option, so a docked laptop keeps its uplink route while still reaching the
printers directly. The module reports occupied seats to aurora from DHCP
leases and ARP checks.

On the LAN interface the firewall opens 53/udp, 67/udp, 53/tcp and 22/tcp.

## Printing

CUPS with two PPDs vendored in `assets/`, both reached over IPP:

| Printer | Address |
| --- | --- |
| `PSGEWIS1` (default) | `10.0.0.10` |
| `PSGEWIS3` | `10.0.0.11` |

[GEPRINT](https://github.com/GEWIS/GEPRINT) listens on 8080. Its own
`openFirewall` is off; `printers.nix` instead opens 8080 **only on the NetBird
interface**, so it is reachable from the mesh and not from the booth LAN or the
uplink. The interface name is read from the NetBird client rather than written
out, so it cannot drift.

Users reach it as `print.gewis.nl`, from the TU/e campus only and after a
Keycloak login; see [NetBird](../cluster/netbird.md). It accepts PDFs, images (PNG,
JPEG, GIF, BMP, TIFF, WEBP) and plain text. GEPRINT has no authentication of its
own; the login and the network around it decide who can print.

### Printing from Nextcloud

The Nextcloud app `geprint` ([RubenLWF/nextcloud-geprint](https://github.com/RubenLWF/nextcloud-geprint),
configured in `cbc-deployments`, enabled in `nextcloud-test` and `nextcloud-prod`) offers "Print" on
PDFs. It has no campus check of its own: nextcloud.test.gewis.nl and cloud.gewis.nl,
like print.gewis.nl, point at router02 and are only reachable from inside TU/e. The
action opens a print dialog in Nextcloud: a preview in Nextcloud's own PDF viewer,
the CUPS printers, and the job options. Pressing Print makes the Nextcloud server
push the PDF to GEPRINT's `/api/print_file`, the endpoint GEPRINT's own page uses.
The file goes from Nextcloud to pcgewisinfo only.

Nextcloud resolves `print.gewis.nl` to the Service `netbird/print-internal`
(`10.96.0.80`, a `hostAliases` entry), so it reaches the NetBird reverse proxy
directly instead of through Traefik and Keycloak. The CiliumNetworkPolicy
`reverse-proxy` admits the Nextcloud pods of those namespaces, and nothing else but
Traefik, to the proxy; see [NetBird](../cluster/netbird.md).

## Fonts

`corefonts` and `vista-fonts` are unfree and allow-listed individually, on top
of Noto (including CJK and colour emoji), Liberation, DejaVu, Ubuntu and Font
Awesome — the page on screen needs Consolas and the usual Microsoft metric
equivalents to render as designed.

## Disk and persistence

`gewis.tmpfsRoot` lays the disk out: `/` is a 2 GiB tmpfs, wiped every boot,
and the NVMe carries an ESP plus a btrfs partition with `/nix` and `/persist`
subvolumes, both `compress=zstd,noatime`.

What survives a reboot is whatever the enabled modules put on `/persist`:

| Path | Kept by |
| --- | --- |
| `/var/lib/nixos`, `/var/lib/systemd`, `/var/log/journal`, `/etc/machine-id` | `gewis.persistence` |
| `/var/lib/comin` | `gewis.comin` |
| `/var/lib/netbird` | `gewis.netbird` |
| `/var/lib/service-pc` | `gewis.servicePc.remote`, the RDP certificate |
| `/etc/ssh/ssh_host_ed25519_key` and its `.pub` | `gewis.admin` |

**A file that is not on that list does not exist after the next boot.** A host
adds its own through `gewis.persistence.extraDirectories` and `extraFiles`.

The sops age key lives at `/persist/var/lib/sops-nix/key.txt`, outside the
tmpfs, so secrets decrypt on boot.

## Updates

`gewis.comin.enable` turns on comin, which `nix/modules/comin.nix` points at
`https://github.com/GEWIS/infra.git`, branch `main`. comin polls that
repo and switches the host, so **pushing to `main` deploys** — including commits
that only touch `s3-01`. A configuration that fails to evaluate simply stops
updates; the running system is untouched.

There is no `nixos-rebuild --target-host` path here: root has no ssh access
(`PermitRootLogin = "no"`).

## NetBird

The client attribute is `netbird`, not the `gewis` default used by `s3-01`. That
name determines the systemd unit, the `nb-netbird` interface and the
`/var/lib/netbird` state directory, so changing it would make the host register
as a **new peer** and lose its mesh address. It is pinned for that reason.

## Secrets

`secrets/pcgewisinfo.yaml` is encrypted to the host's age key and to every
admin in `nix/recipients.nix`, so it can be edited from any admin's machine:

```sh
sops secrets/pcgewisinfo.yaml
```

Adding or removing a recipient goes through `nix/recipients.nix`,
`nix run .#sops-config` and `sops updatekeys secrets/pcgewisinfo.yaml`.

| Secret | Use |
| --- | --- |
| `kioskUrl` | Page the kiosk opens; owned by `gewis` |
| `rdpPassword` | Password for [remote access](../service-pc/remote.md); owned by `gewis` |
| `cbcPassword` | Hashed password for `cbc`; `neededForUsers` |
| `netbird-setupkey` | Setup key the NetBird client enrols with |
| `aurora-pc-usage-key` | Aurora integration key (scope `setInfoPcUsage`) for [dock presence](../dock-presence.md) seat reports |
