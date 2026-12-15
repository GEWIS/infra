# Renovate on infra

This repository's `renovate.json` extends the [shared preset](preset.md) and
adds four things:

- **Automerge only under `flux/**` and `.github/**`.** Flux reconciles those on
  merge, so a merged pull request deploys on its own. Everything else —
  `terraform/` in particular — waits for a manual `tofu apply`, so Renovate
  opens pull requests there but never merges them.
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
