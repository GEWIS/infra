# Kyverno

Kyverno runs in the `kyverno` namespace, installed by the `controllers` layer
(`flux/20_controllers/kyverno/`). Its one policy is in the `config` layer
(`flux/30_config/kyverno/namespace-isolation.yaml`).

## namespace-isolation

A `GeneratingPolicy` that creates the `namespace-isolation`
[network policy](network-policies.md) in every namespace, existing and new, and
keeps it in sync. `flux-system` and `kite` are excluded in the policy's
`matchConditions`.

The generated policies are not in git and Flux does not prune them. A namespace
created while Kyverno is down has none until Kyverno is back.

## Permissions

The background controller may manage `ciliumnetworkpolicies` through
`backgroundController.rbac.clusterRole.extraResources` in the HelmRelease.
