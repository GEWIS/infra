# The repository

NixOS, OpenTofu and Kubernetes configuration for the digital infrastructure of
GEWIS, all in one repository. It is public: everything in `secrets/` is
published as ciphertext, and private age keys are never committed.

## Hosts

| Host | Role | Provisioned by | Updated by |
| --- | --- | --- | --- |
| `pcgewisa` | Service PC: Aurora narrowcasting on two screens | nixos-anywhere, by hand | comin, polling `main` |
| `pcgewisb` | Bar service PC: Aurora narrowcasting on two screens, DMX to the lights, audio and Spotify Connect | nixos-anywhere, by hand | comin, polling `main` |
| `pcgewisc` | Bar service PC: SudoSOS POS and Spotify on a touchscreen | nixos-anywhere, by hand | comin, polling `main` |
| `pcgewisd` | Service PC: SudoSOS POS on a touchscreen | nixos-anywhere, by hand | comin, polling `main` |
| `pcgewisinfo` | Info-screen kiosk; also DHCP and print server for the booth LAN | nixos-anywhere, by hand | comin, polling `main` |
| `s3-01` | SeaweedFS S3 object store, single node | OpenTofu + nixos-anywhere | `tofu apply` |
| `xo-01` | Xen Orchestra management UI, built from source | OpenTofu + nixos-anywhere | `tofu apply` |
| `talos-01`..`03` | 3-node Talos Kubernetes cluster | OpenTofu + Image Factory | `tofu apply` (talos root) |

## Layout

```
flake.nix              nixosConfigurations + devShell
nix/modules/           shared NixOS modules
nix/hosts/<host>/      per-host configuration
secrets/<host>.yaml    sops-encrypted secrets, one file per host
terraform/modules/                shared modules (xcpng-vm, nixos-host)
terraform/10_s3-01/               OpenTofu root: XCP-ng VM + nixos-anywhere (s3-01)
terraform/10_xo-01/               OpenTofu root: XCP-ng VM + nixos-anywhere (xo-01)
terraform/10_talos-hosts/         OpenTofu root: 3-node Talos cluster
terraform/20_talos-bootstrap/     OpenTofu root: in-cluster bootstrap (Cilium, sealed-secrets, Flux Operator)
terraform/30_flux/                stage marker: Flux reconciles flux/
terraform/40_openbao-config/      OpenTofu root: OpenBao mounts and secrets
terraform/40_databases/           OpenTofu root: Postgres roles, MariaDB users + their credentials in OpenBao
terraform/40_seaweedfs-buckets/   OpenTofu root: SeaweedFS buckets + their credentials in OpenBao
terraform/50_authentik-config/    OpenTofu root: authentik's AD source, providers and applications
terraform/50_ssh-certificates/    OpenTofu root: OpenBao SSH CA, signing role and policy
terraform/50_niks3-signing/       OpenTofu root: OpenBao transit key that signs cache.gewis.nl
terraform/60_grafana-config/      OpenTofu root: Grafana organizations and datasources
flux/clusters/gewis-prod/  one Flux Kustomization per layer, entrypoint of the GitOps tree
flux/10_sealed-secrets/    Flux layer: sealed-secrets controller
flux/20_controllers/       Flux layer: operators (cert-manager, Traefik, longhorn, …)
flux/30_config/            Flux layer: cluster-wide objects of those operators
flux/30_openbao/           Flux layer: OpenBao
flux/40_services/          Flux layer: resolver, node exporter, Postgres, MariaDB
flux/50_apps/              Flux layer: authentik, LGTM stack, niks3 Nix cache, UI routes
renovate/gewis.json         shared Renovate preset
docs/                  per-host and cluster operational detail
```

## OpenTofu roots

Each directory under `terraform/` is its own root with its own state object in
the Scaleway bucket `gewis-tfstate` — how that state is stored and who may
touch it is described for `s3-01` in [State](s3-01/state.md), and every root
works the same way. Roots never read each other's state; they share data only
through their `.envrc` variables and the kubeconfig.

The object is the `key` in the root's `backend.tf`, and it does **not** follow
the directory name: it has no numeric prefix and is sometimes shorter
(`10_talos-hosts` → `talos/terraform.tfstate`). Never edit a key to match the
directory; tofu would start from empty state and plan to recreate everything.

The two-digit prefix is the apply order on a fresh setup: lower first, roots
with the same prefix are independent of each other. Prefixes step by 10 so a
new stage takes a free number in a gap instead of renumbering. A stage that is
not a root, like `30_flux` (Flux reconciles `flux/`), is an empty directory
holding a `.gitkeep`.

The top-level `.envrc` exports what every root needs: the state passphrase
from `secrets/tofu.yaml`, `BAO_ADDR`, `KUBECONFIG`/`TALOSCONFIG`, and a
gitignored `.envrc.local` with the operator's Scaleway state-bucket key and XO
token. A root that needs more has its own `.envrc` that runs `source_up` and
then calls `sops_export` or `bao_jwt_export`, so a secret is only in your
shell inside the root that uses it. Each new `.envrc` needs a `direnv allow`,
and without an admin key in `nix/recipients.nix` none of the sops files
decrypt.

Ordering between the later roots follows what they configure: the roots with a
vault provider (`40_*`, `50_*`) need `TF_VAR_bao_jwt`, which their `.envrc`
mints from a live `kubectl`; authentik cannot start before `40_databases`
creates its database, `50_authentik-config` configures the `auth/oidc` mount
`40_openbao-config` creates, `50_ssh-certificates` configures its `ssh` mount,
and Grafana mounts the OIDC Secret `50_keycloak-config` writes.

## Shared modules

`nix/modules` is imported by every host and pulls in:

| Module | Contents |
| --- | --- |
| `common.nix` | Flakes, weekly GC, timezone, immutable users, sshd defaults, firewall on |
| `shell.nix` | zsh as the default user shell, the prompt theme, the base tool set |
| `motd.nix` | The hostname banner shown at login |
| `admin.nix` | `gewis.admin.*` — the `cbc` administrator account, sudo, ssh with a password and a persisted host key |
| `comin.nix` | `gewis.comin.*` — continuous deployment from `main` |
| `netbird.nix` | `gewis.netbird.*` — GEWIS mesh client |
| `persistence.nix` | `gewis.persistence.*` — what survives a reboot on a tmpfs root |
| `tmpfs-root.nix` | `gewis.tmpfsRoot.*` — disko layout for a tmpfs root with `/nix` and `/persist` on one UEFI disk |
| `service-pc/` | `gewis.servicePc.*` — GNOME session, pinned apps, NFC, RDP, and the nightly power-off or, on hosts that stay on, nightly service restart for service PCs |
| `zabbix-agent.nix` | `gewis.zabbixAgent.*` — Zabbix agent |

Every `gewis.*` module is off until a host enables it. `xcpng.nix` sits
alongside them but is imported only by hosts that run on XCP-ng, because it
carries Xen-specific boot and network settings.

Anything a host needs that the others do not — the kiosk's printers, the S3
box's disk layout — stays in `nix/hosts/<host>/`.

## Shell

Normal users get zsh, with completion, autosuggestions, syntax highlighting and
a two-line prompt showing user, host, path, git state, an exit code when the
last command failed, and a `nix` marker inside a dev shell. Commands over one
second get their duration on the right.

**root deliberately keeps bash.** `nixos-anywhere` and `nixos-rebuild
--target-host` pipe POSIX shell fragments over ssh and run them through root's
login shell, so root's shell stays a plain POSIX-compatible bash.

## Working on the repository

```sh
direnv allow      # or: nix develop
```

That provides `opentofu`, `nixos-anywhere`, `sops`, `age`, `ssh-to-age`,
`talosctl`, `kubectl`, `nixfmt` and `jq`. Format with `nix fmt` before
committing.

Flakes only see git-tracked files, so `git add` new files before building or
running `tofu plan`; an untracked file is invisible to the build even though it
is plainly on disk.

Renovate keeps third-party versions current. Patch bumps and floating-tag
digest moves merge automatically; everything else is a pull request a human
merges. See [Renovate](renovate/index.md).

## Checks

`nix flake check` is what CI runs when a change touches `flake.nix`,
`flake.lock`, `nix/`, `.sops.yaml` or `secrets/`: the sops-config sync, every
host's evaluation, and the service-PC VM test. The docs build runs on changes
to `docs/`, `mkdocs.yml` or `nix/packages/docs.nix`. The individual checks:

| Command | Checks |
| --- | --- |
| `nix build .#nixosConfigurations.<host>.config.system.build.toplevel` | one host, no VM test |
| `nix build .#checks.x86_64-linux.service-pc` | the GNOME/RDP VM test |
| `nix build .#checks.x86_64-linux.service-pc.driverInteractive` | the VM test, then `./result/bin/nixos-test-driver` to drive it |
| `nix build .#docs` | the docs build (`mkdocs --strict`: fails on broken links or pages missing from `nav:`) |

`mkdocs serve` previews `docs/` live.

## Secrets

One sops file per host in `secrets/`, plus admin-only files for the state
passphrase, the Talos PKI, the sealing key and authentik. Recipients are
declared in `nix/recipients.nix`; `.sops.yaml` is generated from it with
`nix run .#sops-config`, and `nix flake check` fails if the two drift. The
`adminOnly` list there names the files readable only by admins (`tofu`,
`talos`, `sealed-secrets`, `authentik`, `keycloak`); each host file is readable
by that host's age key and by the admins unless the host sets
`adminReadable = false`.

Private age keys are never committed — `.gitignore` covers `*-age.key` and
`key.txt`. **This repository is public**, so everything in `secrets/` is
published as ciphertext.

## Deploying

The service PCs (`pcgewisa`, `pcgewisb`, `pcgewisc`, `pcgewisd`, `pcgewisinfo`) —
push to `main`; comin polls the repo and switches each host. Every push rebuilds them,
including commits that only touch `s3-01`. Installing a new one is
[Installing a service PC](service-pc/install.md).

The rest lives under `terraform/`, each its own root with its own state, so an
apply to one cannot touch another. `s3-01` — see [the s3-01 docs](s3-01/index.md)
— is applied from `terraform/10_s3-01`; `xo-01` — see [the xo-01
docs](xo-01/index.md) — from `terraform/10_xo-01`; the Talos nodes — see [the
talos docs](talos/index.md) — from `terraform/10_talos-hosts`, after a Talos
template has been imported into Xen Orchestra once.

OpenTofu state is remote, in Scaleway Object Storage, locked with native S3
conditional writes and encrypted client-side. Every operator uses their own
Scaleway API key in a gitignored `.envrc.local`; access is granted by IAM on a
dedicated Project, so offboarding is revoking one key and nothing shared gets
rotated. The encryption passphrase comes from `secrets/tofu.yaml` via `.envrc`
and is not an access credential.
