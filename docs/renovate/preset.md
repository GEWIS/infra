# The shared preset

`renovate/gewis.json` is the one Renovate configuration all four GEWIS GitOps
repositories extend. Every setting in it has a reason:

- **`ignorePaths: []`** — `config:recommended` inherits `:ignoreModulesAndTests`,
  whose `ignorePaths` contain `**/test/**`. That hides real deployments that
  happen to live under a `test/` directory: `CBC/webhost/test` in k8s-apps,
  `nextcloud/overlays/test` in cbc-deployments, `sudosos/overlays/test` and
  `parelpracht/overlays/test` in abc-deployments. Clearing the list makes
  Renovate see all of them.
- **`flux` and `kubernetes` on `/\.ya?ml$/`** — the `kubernetes` manager ships
  with no default file patterns, so the raw `image:` references in the
  deployment repositories would stay invisible. The broad pattern also matches
  the `*/test/*` files once `ignorePaths` is cleared. The sops-encrypted
  `secrets/*.yaml` parse to no Kubernetes documents and are skipped harmlessly.
- **GEWIS images excluded** — the pattern `/(^|[./])gewis[./]/` matches
  `ghcr.io/gewis/…`, `registry.net.gewis.nl/…` and
  `abc.docker-registry.gewis.nl/…` without copying any hostname: those images
  are deployed by `gewis-deployments[bot]` or by maintainers, and Renovate must
  leave them alone.
- **Floating tags pinned to a digest** — `alpine`, `latest` and `nonroot`
  carry no version, so no version bump can ever move them. `pinDigests` is the
  only way Renovate can track them, and it then opens a pull request whenever
  the tag moves.
- **Patch and digest updates merge automatically** — Renovate merges them
  itself once the checks pass, on its next run. `platformAutomerge` is off
  because GitHub's native auto-merge ignores the ruleset bypass Renovate has
  on `main` and would wait forever for a review. A patch bump and a floating
  tag that moved are the smallest possible changes, and rolling one back in
  GitOps is a `git revert`. Everything else opens a pull request a human
  merges.
- **Releases age for three days before Renovate proposes them** —
  `minimumReleaseAge` holds back any version published less than three days
  ago, in every repository and for every update type. Every merge reaches
  production through Flux or comin regardless of who merges, so a brand-new,
  possibly broken release never gets there — the protection covers hand-merges
  as much as automerges.

`postUpdateOptions: gomodTidy` keeps `go.mod` tidy after a Go module bump —
cbc-deployments carries one Go module.

## Adopting it

A new repository copies this three-line `renovate.json` into its root, and an
organization owner adds the repository to the
[App installation](index.md):

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>GEWIS/infra//renovate/gewis"]
}
```

The preset resolves against `main` of this repository, so a change here takes
effect in every repository on its next run.
