# Dock presence

`gewis.dockPresence` detects which laptop is plugged into which dock. It is defined
in `nix/modules/dock-presence.nix`, imported by every host through
`nix/modules/default.nix`, and does nothing until a host sets
`gewis.dockPresence.enable`. No host enables it yet.

A dedicated adapter is wired to an isolated switch that only the docks sit on.
The module runs a DHCP server there, so a docked laptop gets an address and
announces its hostname. Every interval the module ARP-checks each leased address
and reports the occupied seats to aurora's PC map through
`POST /api/handler/screen/info/pc-usage`.

```nix
gewis.dockPresence = {
  enable = true;
  interface = "enp3s0";
  docks = {
    "00:11:22:aa:bb:cc" = "3";
  };
  aurora.apiKeyFile = "/run/secrets/aurora-pc-usage";
};
```

## Options

| Option | Default | Meaning |
| --- | --- | --- |
| `interface` | none | Adapter on the dock switch. NetworkManager ignores it. |
| `address`, `prefixLength` | `10.99.0.1`, `24` | Static address of `interface`. |
| `dhcpRange` | `10.99.0.50` to `10.99.0.250` | Addresses handed to docked laptops. |
| `leaseTime` | `10m` | Short, so a laptop that has left stops holding a lease. |
| `interval` | `30` | Seconds between checks and reports. Keep well under aurora's 5-minute staleness window. |
| `docks` | `{ }` | Dock MAC to aurora seat id. Must not be empty. |
| `aurora.url` | `https://aurora.gewis.nl` | Base URL of aurora core. |
| `aurora.apiKeyFile` | none | Runtime path to a key with the `setInfoPcUsage` scope. |

## Rules

The DHCP server must never send a default gateway or DNS server. The module sends
empty `router` and `dns` options, so a docked laptop keeps its own default route
over its uplink.

aurora's PC map only knows seats `"1"` to `"10"`, and any other id is folded into
`vdesktop`. A seat listed in `docks` must not also be reported by
`Send-PcUsage.ps1`, or the two sources overwrite each other.

The API key is read from `aurora.apiKeyFile` at runtime through systemd
credentials. It is never written to the Nix store.

## Finding the MAC of a new dock

Each lease event is logged with the MAC, the IP, the hostname, and the seat the
MAC maps to, or `dock=unknown` when the MAC is not in `docks`:

```console
$ journalctl -t dock-presence-lease | grep dock=unknown
```

Add the MAC from that line to `docks` with the seat it belongs to.
