# databases

How HA Postgres and MariaDB are placed on this cluster, why the redundancy lives
where it does, and how they are backed up.

Both engines are deployed and reconciled by the `services` layer: one
CloudNativePG cluster in the `postgres` namespace and one mariadb-operator cluster
in the `mariadb` namespace. Applications get a role or user and a database each
from one OpenTofu root, `terraform/40_databases`, and reach the primary by name
over verified TLS.

## The stack per engine

**Postgres — CloudNativePG.** Three instances, one primary and two replicas, each
its own PVC on the replica-1 class. Streaming replication, automatic failover in
seconds, a lost replica rebuilt from its peers. The operator makes the
three-instance layout nearly free to run.

**MariaDB — mariadb-operator.** Three pods, one primary and two replicas, each on
its own replica-1 PVC. Semi-synchronous replication, automatic failover by the
operator. A replica that loses its place in the binary log is rebuilt from a
fresh physical backup of a ready replica (`replica.recovery` with the
`mariadb-replica` `PhysicalBackup` template). It is the same layout as Postgres,
and it is the topology the operator supports point-in-time recovery on.

Storage HA and backups are orthogonal: the choice above is unaffected by how
backups are taken.

## Replicate at the database layer, never at both

A database that replicates itself must sit on single-replica storage. The failure
mode to avoid is stacking the database's own replication on top of Longhorn's, so
the same bytes are mirrored twice by two layers that do not know about each other.

Count the copies for a three-instance database:

| Layout | DB instances | Longhorn replicas/vol | Total copies | Real HA |
| --- | --- | --- | --- | --- |
| single instance, normal Longhorn | 1 | 3 | 3× | storage-only, reattach with downtime |
| three instances, replica-1 Longhorn | 3 | 1 | 3× | yes, database-layer failover |
| three instances, normal Longhorn | 3 | 3 | 9× | yes, wastefully |

The single-instance and three-instance-replica-1 layouts store the data the same
3×. The difference is only how those three copies are spent: three block-mirrors
of one process, or three independent database replicas. For equal disk the second
buys real HA — automatic failover instead of a volume reattach — so it is the
choice. The 9× layout is the anti-pattern and is rejected outright.

The rule that falls out: **database volumes go on a `numberOfReplicas: 1` storage
class, and the database owns its own redundancy.** Losing a node takes one
instance with it; the operator rebuilds a fresh replica from the survivors.

## Test versus production

The current cluster is a test bed — three nodes with a 300 GiB Longhorn data disk
each. The production cluster is sized far larger, so the disk-pressure and
per-node footprint concerns of running two HA engines plus the LGTM stack do not
carry over. The design above is written for production; on the test cluster, size
PVCs down accordingly.
