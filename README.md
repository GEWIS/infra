# CBC infra

NixOS, OpenTofu and Kubernetes configuration for the digital infrastructure of GEWIS. Managed and build by the CBC.

## Context
This repo is the beating heart of the CBC. This is open for everybody to learn from. For contribution, please consult the CBC first, by emailing cbc@gewis.nl

### Deployment on the Kubernetes
If you want to deploy on the Kubernetes cluster. You are able to do so by following the instructions on the [k8s-apps repository](https://github.com/GEWIS/k8s-apps). 

### Getting a domain name under *.gewis.nl // Getting access to a database // Getting an email address for your app.
Please contact the CBC via cbc@gewis.nl, we are happy to help.

## Usage
If you are a member of the CBC, you can access the kubernetes cluster if you are connected [Netbird](https://nb.gewis.nl). AFter connecting to Netbird you can use the the `kubeconfig.yaml` to access via tools like `kubectl`, `flux` and `k9s`.

## Documentation

The technical documentation — the hosts, the repository layout, the cluster and
everything around it — is published at <https://gewis.github.io/infra/>, built
from `docs/` on every push to `main`. Start at the
[overview](docs/index.md) or the
[repository page](docs/repo.md).
