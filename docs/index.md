# CBC infra

Operational documentation for the GEWIS CBC infrastructure: the NixOS hosts, the
OpenTofu that provisions them, and the Flux GitOps tree reconciled into the Talos
Kubernetes cluster.

## The cluster

The centre of the infrastructure is the three-node [Talos Kubernetes
cluster](talos/index.md). What runs inside it:

| Topic | What it covers |
| --- | --- |
| [cluster](cluster/index.md) | Flux layering, ingress, certificates, DNS, OpenBao |
| [databases](databases/index.md) | HA Postgres and MariaDB placement and their backup model |
| [authentication](auth/index.md) | Identity providers, logging in, and the authorization model |
| [observability](observability/index.md) | The LGTM stack and its tenancy model |
| [seaweedfs-buckets](seaweedfs-buckets/index.md) | S3 buckets and the credentials the cluster reads for them |
| [seaweedfs-backup](seaweedfs-backup/index.md) | The daily off-site copy of the SeaweedFS buckets to Scaleway |
| [ssh-certificates](ssh-certificates/index.md) | OpenBao as the CA for short-lived SSH user certificates |
| [renovate](renovate/index.md) | What keeps third-party versions current in the GitOps repositories |

## Hosts

| Host | Role |
| --- | --- |
| [pcgewisa](pcgewisa/index.md) | Service PC: Aurora narrowcasting on two screens |
| [pcgewisb](pcgewisb/index.md) | Bar service PC: Aurora narrowcasting on two screens, DMX to the lights, audio and Spotify Connect |
| [pcgewisc](pcgewisc/index.md) | Bar service PC: SudoSOS POS and Spotify on a touchscreen |
| [pcgewisd](pcgewisd/index.md) | Service PC: SudoSOS POS on a touchscreen |
| [pcgewisinfo](pcgewisinfo/index.md) | Info-screen kiosk; DHCP and print server for the booth LAN |
| [s3-01](s3-01/index.md) | SeaweedFS S3 object store, single node |
| [xo-01](xo-01/index.md) | Xen Orchestra management UI, built from source |

What the five service PCs share, and how to install another, is
[Service PCs](service-pc/index.md).

The repository itself — its layout, its shared modules, and how to work on it —
is [The repository](repo.md).
