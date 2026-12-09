# Scripts

Helper scripts run manually against the cluster (not applied by Flux).

- [patch-ateom-privileged.sh](patch-ateom-privileged.sh) - patches the substrate ateom worker Deployment to `privileged: true`.
  Re-run after every ate-controller restart, since the operator reverts the patch.
  Background: [docs/substrate-bootstrap-requirements.md](../docs/substrate-bootstrap-requirements.md) section 6b.
