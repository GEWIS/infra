# Agent instructions

One repository for the GEWIS CBC infrastructure: NixOS hosts under `nix/`,
OpenTofu roots under `terraform/`, and the Flux tree under `flux/`. The
technical reference is `docs/` — start at [docs/repo.md](docs/repo.md) for the
host list, layout, checks and secrets. This file carries only the working
rules; facts about the infrastructure live in the docs, not here.

## Association context
This repo belongs to the study association GEWIS, based in Eindhoven, the Netherlands.
If more information is useful, you can check gewis.nl. GEWIS has a few technical committees,
this repository is owned by the CBC (digital infrastructure and self hosting committee).
Some other commmittees write software themselves, and also deploy on the k8s cluster, they use
this repo for context. These committeees are most likely the ABC, who writes most of the software,
but there are also other committees. It might worth checking with your user to which
committee they belong to beter understand what is needed. They might belong to multiple 
committees. Only the CBC is allowed to create PRs on this repo,
for other committees, deployment should be possible fully via 
[k8s-apps](https://github.com/GEWIS/k8s-apps) and downstream repos.
Check out the README.md on the k8s-apps
If a database, email account or other things are needed that are defined in this repo,
please ask your human to send an email to cbc@gewis.nl. AGENTS ARE NOT ALLOWED 
TO SEND EMAILS TO cbc@gewis.nl.


## Working in this repository

- **This repository is public.** Work in the main worktree; never commit or
  push. Everything under `secrets/` is published as ciphertext; private age
  keys are never committed.
- Commits use conventional prefixes (`feat:`, `fix:`, `chore:`, `refactor:`,
  `ci:`, `test:`).
- Comments and docs reflect the current state of the code: never reference old
  versions of it, and never mention why a decision was made over alternatives.
  Comments in code are minimal and only for unorthodox decisions; code that
  needs explaining should be refactored.
- The naming is "service PC", never "desktop".
- Firewall rules for the mesh use `config.gewis.netbird.interface`, never the
  literal interface name.
- Permissions in authentik are granted only to access groups
  (`access-<app>[-<scope>]-<level>`), declared as `access` entries in
  `terraform/50_authentik-config/apps/<group>/<app>.yaml`. Never bind an
  application, policy, claim or app role mapping to a radix or admin group
  (such as `cbcadmin*`) or to a user; give a team access by listing its group as
  a member of the access group. A new authentik application is a new file under
  `apps/<group>/`, not new resources. The convention is in [docs/auth/groups.md](docs/auth/groups.md).

## One source of truth, enforced by code

Never solve a consistency problem with documentation. When the same value is
needed in two places (a tenant list, a group name, a hostname), derive every
copy from one source in code, so a change in one place cannot leave another
stale. A docs page that says "remember to also update X" is a bug, not a fix.
If deriving it properly is hard, say so and design it; do not hand-copy the
value and document the duplication.

## Keep the docs in step with the code

`docs/` is not an afterthought — it is published as a site at
<https://gewis.github.io/infra/> and is how operators understand this
infrastructure. When you change how something works, update the matching page in
the same change:

- New host, service, OpenTofu root or Flux layer → add or extend its page under
  `docs/`, and add it to `nav:` in `mkdocs.yml` (the build runs `--strict`, so an
  unlisted page or a broken link fails CI).
- Changed behaviour, paths, commands, addresses or secrets → correct every page
  that describes them. Search `docs/` for the old value before you assume it is
  only in one place.
- Removed something → delete its page and its `nav:` entry.
- Docs describe the desired state of the infrastructure, not how to get there:
  the end result, not the steps taken to reach it; no command lists, no order of
  operations, no procedural instructions.
- `docs/service-pc/options.md` is a hand-written table of `gewis.servicePc`
  options and is edited alongside `nix/modules/service-pc/options.nix`.

One page per `##`-level topic; keep pages short. Cross-link between pages with
relative links (`../talos/index.md`), never absolute URLs.

## Tell the user you did this

Whenever you touch this repo, state in your reply whether the docs needed a
change and what you did about it — even when the answer is "no docs change
needed". The user relies on that line to trust the docs stay accurate.

## Verifying docs

`nix build .#docs` builds the site and fails on broken links or unlisted pages
— see [Checks](docs/repo.md#checks). `mkdocs serve` previews it locally.
