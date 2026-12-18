# pcgewisb

The bar's Aurora node. A service PC with two screens, each showing one Aurora
page fullscreen, that also forwards the core's DMX frames to the bar lights,
plays its audio and is the bar's Spotify Connect speaker.

| Monitor | What is on it |
| --- | --- |
| 1 (left) | Firefox on the URL in the `leftScreenURL` secret |
| 2 (right) | Firefox on the URL in the `rightScreenURL` secret |

`/home/gewis` is carried on `/persist`, so the browser profiles and the
session's PipeWire state survive the root filesystem being wiped on every
boot.

It is never powered off at night. Instead, every night the screens are put back
side by side if they have ended up mirrored; see
[Putting the screens back](../service-pc/touch.md#putting-the-screens-back).
At 04:30 both browsers, `aurora-lights-proxy`, `aurora-audio-player` and
`spotifyd` are restarted; see
[Nightly restart](../service-pc/options.md#nightly-restart).

## Aurora services

Two Python services from the `GEWIS/aurora-*` repositories run next to the
session:

| Unit | Runs as | Source | What it does |
| --- | --- | --- | --- |
| `aurora-lights-proxy.service` | system, `DynamicUser` | [aurora-lights-proxy](https://github.com/GEWIS/aurora-lights-proxy) | Receives DMX frames from the core over Socket.IO and forwards them as ArtNet to the lighting controller |
| `aurora-audio-player.service` | user, in the `gewis` session | [aurora-audio-player](https://github.com/GEWIS/aurora-audio-player) | Listens on the core's `/audio` namespace and plays the URLs it is told to through the session's PipeWire |

Both sources are pinned as non-flake inputs in `flake.nix`, so `flake.lock`
holds the commit each unit runs. Bump one with:

```sh
nix flake update aurora-lights-proxy
nix flake update aurora-audio-player
```

Each unit runs `main.py` from its input with a `python3.withPackages`
environment that carries the `requirements.txt` dependencies from nixpkgs,
and restarts five seconds after any exit. The audio player is a user unit so
it shares the session's PipeWire with the browsers; it starts with the
session, not with the display, and needs no window.

## Network

| Interface | Role |
| --- | --- |
| The other wired port | Uplink, DHCP client via NetworkManager |
| `lights` | Lighting controller, static `169.254.0.1/16`, unmanaged by NetworkManager |

The lights proxy sends ArtNet to `169.254.0.2`, the address the controller
is set to; it sits on its own link because it must not be on the general
network. The controller port is named `lights` by a systemd link file that
matches its MAC address `ac:15:a2:02:de:16`, so its name does not change when
PCI devices move. A replaced network card needs its MAC in
`nix/hosts/pcgewisb/networking.nix`. `lights` is excluded from NetworkManager
(which GNOME enables), or its DHCP profile would take the port and leave it
without `169.254.0.1`. Without that address the ArtNet traffic follows the
default route out of the uplink and never reaches the controller, while the
proxy keeps reporting healthy to the core.

If the lights stay dark, check the link before the proxy:

```sh
ip -br addr show lights       # 169.254.0.1/16, UP
ip route get 169.254.0.2      # must say "dev lights"
ping -c3 169.254.0.2
sudo nix run nixpkgs#tcpdump -- -ni lights udp port 6454   # ~40 packets/s
```

The proxy sends about 40 ArtNet packets a second even when the core sends
nothing. Whether frames arrive from the core shows with `LOG_LEVEL=DEBUG` in
its secret, as `Received NN DMX packets since last log` lines.

## Spotify Connect

`spotifyd.service` is a user unit in the `gewis` session, like the audio
player, so it plays through the same PipeWire. It is logged in to one Spotify
account and shows up as the speaker **[Use me] GEWIS Speakers** in the official
apps of everyone using that account. LAN discovery is off, so it opens no
ports and is not offered to other accounts.

| Setting | Value |
| --- | --- |
| Volume control | none: Spotify's volume slider does nothing, set the level with `wpctl` |
| Normalisation | on |
| Audio cache | off: librespot's cache size limit prunes every file under the cache path, including the login |
| MPRIS | off |

The account's credentials live in `/home/gewis/.cache/spotifyd`, which
survives reboots with the rest of
`/home/gewis`. The unit only starts once
`/home/gewis/.cache/spotifyd/oauth/credentials.json` exists. Log in once from a
terminal in the [remote session](../service-pc/remote.md); the login page
redirects to `localhost:8000`, so the browser has to run on this PC:

```sh
spotifyd authenticate --cache-path ~/.cache/spotifyd
systemctl --user start spotifyd
```

An `oauth/credentials.json` copied from another spotifyd's cache directory
into `/home/gewis/.cache/spotifyd/oauth/`, owned by `gewis`, works the same.

```sh
systemctl --user -M gewis@ status spotifyd
journalctl --user-unit spotifyd
```

## Audio

`services.pipewire` with the PulseAudio shim is enabled for the session, which
is what both libvlc and Firefox talk to. Pick the output device as the
session user:

```sh
sudo -u gewis XDG_RUNTIME_DIR=/run/user/1000 wpctl status            # lists the sinks
sudo -u gewis XDG_RUNTIME_DIR=/run/user/1000 wpctl set-default <id>  # selects one
```

## Graphics

The PC has a GeForce GTX 1650 (TU117) next to the onboard Intel HD 530, and
runs NVIDIA's driver with the open kernel modules. See
[NVIDIA driver](../nvidia.md).

## Secrets

`secrets/pcgewisb.yaml` carries, besides `cbcPassword`, `rdpPassword` and
`netbird-setupkey`, the two screen URLs and one environment file per Aurora
unit. Each environment file is a multi-line string that systemd reads as
`EnvironmentFile`; `LOG_LEVEL` is `INFO` on the units and a line here
overrides it:

```yaml
leftScreenURL: https://<aurora core>/...
rightScreenURL: https://<aurora core>/...
aurora-lights-proxy: |
  URL=https://<aurora core>
  API_KEY=<key for the lights proxy>
aurora-audio-player: |
  URL=https://<aurora core>
  API_KEY=<key for the audio player>
```

A changed `aurora-lights-proxy` restarts its unit on the next switch. The
audio player is a user unit, which sops-nix cannot restart; log out or
`systemctl --user -M gewis@ restart aurora-audio-player` after changing its
key.

## Installing

[Installing](../service-pc/install.md), with the secrets above. After the
first boot check the Aurora units and spotifyd as well as the session:

```sh
systemctl status aurora-lights-proxy
systemctl --user -M gewis@ status aurora-audio-player
systemctl --user -M gewis@ status spotifyd
```

## Remote access

Remote control is enabled and reachable over the NetBird mesh only.
See [Remote access](../service-pc/remote.md).

## Monitoring

The Zabbix agent answers checks over the NetBird mesh only.
See [Zabbix agent](../zabbix-agent.md).
