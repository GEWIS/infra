# Renovate on infra

This repository's `renovate.json` extends the [shared preset](preset.md) and
adds four things:

- **Automerge stays limited to what cannot break a deploy.** Patch bumps and
  floating-tag digest moves (from the [shared preset](preset.md)) merge on
  their own, as does every GitHub Actions bump under `.github/**` — action
  tags only ever move a major version, and those changes run no deploy.
  `terraform/` is carved out: a merged bump
  sits in `main` until the next manual `tofu apply` absorbs it, so even a
  patch there stays a reviewed pull request. Everything else — `flux/**`
  minor, the weekly `flake.lock` PR — is a pull request a human merges.

- **`flake.lock` is maintained weekly.** The nix manager is enabled here with
  lock-file maintenance: one pull request a week that refreshes the lock file.
  It is merged by hand, because comin deploys every push to `main`.
- **Cilium lands as a single pull request.** The chart version in
  `terraform/20_talos-bootstrap` and the dashboard tag fetched in
  `terraform/60_grafana-config/dashboards.tf` are grouped, so the dashboard
  cannot drift from the agent that serves its metrics. See
  [Dashboards](../observability/dashboards.md).
- **Talos and Kubernetes versions stay manual.** The `talos_version` and
  `kubernetes_version` locals in `terraform/10_talos-hosts` are deliberately
  not tracked: upgrades run through `talosctl upgrade`, and bumping the local
  alone upgrades nothing. See the [Talos template](../talos/template.md).
