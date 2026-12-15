# LibreDB Studio is the database UI

[LibreDB Studio](https://github.com/libredb/libredb-studio) at
`https://libredb.gewis.nl` is a web SQL editor for browsing and querying
databases. It is a single pod installed by `flux/50_apps/libredb/` from the
chart `libredb-studio` at `https://libredb.org/libredb-studio/`.

## Login

Login goes through Keycloak with the `libredb` client from `oidc_clients` in
`terraform/50_keycloak-config/locals.tf` (see [Keycloak](../keycloak/index.md#oidc-clients)).
The `ExternalSecret` `libredb-oidc` copies its `client_id` and `client_secret`
from OpenBao `keycloak/libredb/libredb` into the keys the chart reads. Studio
sends users straight to Keycloak; it has no local accounts.

Studio reads the `groups` claim. Only `CBC - Application Hosting Team (ADM)` may
sign in, and its members are Studio admins. Anyone else is refused.

## State

Saved connections, queries and the session signing key live in SQLite on a
Longhorn volume mounted at `/app/data`. The session signing key is generated on
first start and also seals the passwords of saved connections, so losing the
volume logs everyone out and makes saved connection passwords unreadable.

## Connections

No connections are preconfigured. An admin adds one in the UI with the in-cluster
service name of the database, for example the read-write service of a
[CloudNativePG cluster](../databases/index.md), and its credentials.
