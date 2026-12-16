# Renovate

[Renovate](https://docs.renovatebot.com/) — the Mend-hosted GitHub App, whose
pull requests are authored by `app/renovate` — keeps every third-party version
in the GitOps repositories current: Helm releases and container images in the
Flux tree, container images and Terraform providers in the deployment repos,
and `flake.lock` here.

| Repository | What Renovate updates | How pull requests are merged |
| --- | --- | --- |
| [infra](infra.md) | `flake.lock`, everything under `flux/`, GitHub Actions, Terraform providers and modules, the Cilium chart and its dashboard | patch, digest and Actions updates automerge; the rest by hand |
| [k8s-apps](https://github.com/GEWIS/k8s-apps) | Helm releases and container images | patch and digest updates automerge; the rest by hand — a merge deploys to production through Flux |
| [cbc-deployments](https://github.com/GEWIS/cbc-deployments) | container images in the raw deployments | patch and digest updates automerge; the rest by hand |
| [abc-deployments](https://github.com/GEWIS/abc-deployments) | third-party sidecar images only; GEWIS-built images are bumped by their own release pipelines | patch and digest updates automerge; the rest by hand |


Every repository carries a **Dependency Dashboard** — a live issue titled
"Dependency Dashboard" in its issue tracker
([infra](https://github.com/GEWIS/infra/issues),
[k8s-apps](https://github.com/GEWIS/k8s-apps/issues),
[cbc-deployments](https://github.com/GEWIS/cbc-deployments/issues),
[abc-deployments](https://github.com/GEWIS/abc-deployments/issues)) listing
every available update and everything Renovate is holding back.

The App is installed with selected repositories: a repository appears only
once an organization owner adds it at
<https://github.com/apps/renovate> → Configure → Repository access. A
repository that is not in the installation is never scanned, no matter what
configuration its root carries.

All repositories extend one configuration, [the shared preset](preset.md);
[infra](infra.md) layers its own specifics on top.
