# Grafana Cloud (`kubegit.grafana.net`)

The observable stack for the `home-cluster` is **Grafana Cloud** (stack slug `kubegit.grafana.net`), not an
in-cluster Prometheus/Loki/Grafana. Everything in this directory is Grafana Cloud configuration kept
as code so it is PR-reviewed and secret-free; nothing here is reconciled by Flux.

## Quick Links

- [Home Cluster Dashboards Folder](https://kubegit.grafana.net/dashboards/f/home-cluster) — every dashboard
  listed under [Dashboards](#dashboards-home-cluster-folder) below.
- [Puck, KAgent & Agent Substrate Dashboard](https://kubegit.grafana.net/d/hc-puck-substrate/puck-kagent-and-agent-substrate)
  — Puck agent runs, KAgent controller/worker activity and Substrate ATE pod lifecycle.
- [Built-in Kubernetes Monitoring](https://kubegit.grafana.net/a/grafana-k8s-app) — the Grafana Kubernetes
  Monitoring app on `kubegit.grafana.net`.
- [Alert Rules](https://kubegit.grafana.net/alerting/list) — the active alert rules in the `Home Cluster`
  folder.
- [Fleet Management](https://kubegit.grafana.net/a/grafana-collector-app) — Alloy collectors and the Fleet
  pipelines they pull from Grafana Cloud.

## Collector deployment

`flux/apps/base/monitoring/grafana-cloud/` deploys the [`grafana/k8s-monitoring`](https://github.com/grafana/k8s-monitoring-helm)
chart (Alloy + Fleet Management) into the `monitoring` namespace through the
`flux/apps/dev/monitoring/grafana-cloud/ks.yaml` Flux `Kustomization`:

- `helmrelease.yaml` — chart `k8s-monitoring` **4.6.4** from the `grafana` HelmRepository, cluster name
  `home-cluster`, Alloy presets `large`/`root`/`host-network`/`host-storage`/`host-cgroup`/`clustered`/
  `service-discovery`/`filesystem-log-reader`/`daemonset`/`otel-receiver`, an `otel-receiver` extra
  Service, plus `node-exporter`, `kube-state-metrics`, Beyla and the SDK injector (`opencost` disabled).
- Fleet Management is enabled (`collectorCommon.alloy.remoteConfig`) against
  `https://fleet-management-prod-012.grafana.net`, so Alloy pulls its pipelines from Grafana Cloud
  instead of from local ConfigMaps.
- `externalsecret.yaml` — syncs the Fleet Management credential from Vault (`secret/monitoring/grafana-cloud`)
  into the `grafana-cloud-credentials` Secret consumed by the HelmRelease `valuesFrom`. The only thing
  referenced in Git is the variable lookup; no token or credential is committed.
- `flux/apps/base/network-policies/monitoring/grafana-cloud-netpol.yaml` allows the collectors' egress.

## Fleet pipelines

Pipelines live in [`pipelines/`](./pipelines) as `fleet.ext.grafana.app/v1alpha1` `Pipeline` objects and
are applied by hand with the `gcx` CLI (authenticated against the `kubegit.grafana.net` stack):

```bash
# Create a pipeline for the first time
gcx fleet pipelines create --pipeline-file monitoring/grafana-cloud/pipelines/home-cluster-pod-logs.yaml

# Update an existing pipeline after editing it in a PR
gcx fleet pipelines update --pipeline-file monitoring/grafana-cloud/pipelines/home-cluster-pod-logs.yaml

# Show what Grafana Cloud currently holds
gcx fleet pipelines list
```

Each pipeline's matchers select the Alloy collectors it applies to; the `Home Cluster` pipelines match
`workloadType="daemonset"`, `source="k8s-monitoring"`, `cluster="home-cluster"`. Secrets inside the
Alloy contents must be `sys.env(...)` lookups (`GCLOUD_RW_API_KEY` for the Loki write endpoint) so no
credential is stored in Grafana Cloud's pipeline definition or in Git.

| File | `spec.name` | Purpose |
| --- | --- | --- |
| `pipelines/home-cluster-pod-logs.yaml` | `home_cluster_pod_logs` | Discovers pods, drops `kube-system`/`kube-public`/`kube-node-lease`, labels `namespace`/`pod`/`container`/`service_name`/`cluster` and pushes to Loki (`logs-prod-018.grafana.net`). |

## Dashboards (`Home Cluster` folder)

The Grafana Cloud UI is the source of truth for dashboards and alerts (they are defined in the
`Home Cluster` folder, not in this repo). Active dashboards:

| Dashboard | What it covers |
| --- | --- |
| CloudNativePG | Postgres cluster health — instances, replication lag, WAL/backups, connections. |
| AgentGateway AI Traffic | Requests, tokens, latency and errors per model/route through `agentgateway-system`. |
| Flux Cluster Stats | Cluster-level Flux reconciliation counts and timing from the Flux controllers. |
| Flux Control Plane | Per-Kustomization/HelmRelease readiness and reconcile failures in `flux-system`. |
| Puck / KAgent / Agent Substrate | Puck agent runs, KAgent controller/worker activity and Substrate ATE pod lifecycle. |

Add new dashboards to the same `Home Cluster` folder so alert rules keep pointing at folder-local data.

## Alerting

Ten alert rules are active in the `Home Cluster` folder under Grafana Cloud Alerting (managed in the UI,
not in this repo), including:

- **`HomeClusterDown`** — dead-man's-switch on the fleet's own heartbeat: fires when the cluster stops
  reporting (Collector/heartbeat metric absent) so a cluster outage still pages a human.
- Collector, node, storage (Longhorn), database (CloudNativePG) and Flux reconciliation rules.

Notifications route through the `puck-agent-webhook` contact point to
`https://events.kubegit.com/grafana`, which terminates at the Bearer-authenticated Argo Events webhook
EventSource (`flux/apps/base/argo-events/event-sources/alertmanager.yaml`) that dispatches firing
alerts to `puck-agent`.

## Validation

```bash
./scripts/check-grafana-cloud.sh
```

The script parses every `.yaml`/`.yml` under `monitoring/grafana-cloud/` (PyYAML `safe_load_all` when
available, otherwise a basic syntax check) and fails if any file contains a Grafana Cloud service-account
token or a literal credential assignment that is not a `sys.env(...)`/variable lookup.
