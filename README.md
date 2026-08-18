# Kubernetes CI/CD & Infrastructure Automation

Provisions an AKS cluster from scratch with Terraform, builds and
deploys a containerized app to it on every push via Azure DevOps
Pipelines, and layers Prometheus + Grafana on top for cluster and
application monitoring.

## Why this exists

Three things that are usually done by hand — spinning up a cluster,
wiring a pipeline to it, and getting monitoring in front of it — done
as repeatable, version-controlled steps instead of one-off portal
clicks.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│  terraform/                                                      │
│  terraform apply  ──▶  Resource Group                            │
│                         ├── Azure Container Registry              │
│                         ├── Log Analytics Workspace                │
│                         └── AKS Cluster (autoscaling 2-5 nodes)     │
│                              └── ACR pull role assignment            │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  pipelines/azure-pipelines.yml — on every push to app/ or k8s/    │
│                                                                     │
│  Build ──▶ Test ──▶ Docker build+push to ACR ──▶ Deploy to AKS     │
│                                                        │             │
│                                                        ▼             │
│                                          kubectl apply:               │
│                                            k8s/namespace.yaml          │
│                                            k8s/deployment.yaml          │
│                                            k8s/service.yaml              │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  monitoring/ — installed via the pipeline's Monitoring stage       │
│                                                                     │
│  helm install kube-prometheus-stack                                │
│    ├── Prometheus  ── scrapes demo-app via the ServiceMonitor        │
│    │                   defined in k8s/service.yaml                    │
│    ├── Alertmanager                                                    │
│    └── Grafana     ── auto-loads monitoring/grafana-dashboard.json      │
└─────────────────────────────────────────────────────────────────┘
```

## Repo layout

```
terraform/
  providers.tf              azurerm provider + backend config
  variables.tf                Inputs: region, node counts, VM size, etc.
  main.tf                       Resource group, ACR, AKS cluster, role assignment
  outputs.tf                     Cluster name, ACR login server, kubeconfig, etc.
  terraform.tfvars.example        Copy to terraform.tfvars and edit
app/
  app.py                     Demo Flask service — /health, /metrics
  requirements.txt
  Dockerfile
k8s/
  namespace.yaml              demo-app namespace
  deployment.yaml               2-replica Deployment with liveness/readiness probes
  service.yaml                    ClusterIP Service + ServiceMonitor for Prometheus
monitoring/
  prometheus-values.yaml       Helm values for kube-prometheus-stack
  grafana-dashboard.json         Dashboard auto-provisioned into Grafana
pipelines/
  azure-pipelines.yml           Terraform plan/apply + app Build/Deploy + Monitoring install
```

## How the pieces connect (the part worth explaining in an interview)

1. **Terraform provisions the cluster and grants it pull access to
   ACR** via a role assignment on the AKS cluster's kubelet managed
   identity — no `imagePullSecrets` stored in the cluster, no
   registry credentials to rotate manually.

2. **The pipeline never hardcodes the image tag.** `k8s/deployment.yaml`
   ships with a placeholder (`image: __IMAGE__`); the `DeployToAKS`
   stage does `sed -i "s#__IMAGE__#$(acrName).azurecr.io/demo-app:$(tag)#"`
   right before `kubectl apply`, so every deploy is traceable to a
   specific Azure DevOps build ID.

3. **Monitoring wires itself up automatically.** `k8s/service.yaml`
   includes a `ServiceMonitor` resource, and
   `monitoring/prometheus-values.yaml` sets
   `serviceMonitorSelectorNilUsesHelmValues: false` so Prometheus
   watches for ServiceMonitors across all namespaces. The result:
   deploying the app is what makes it show up in Grafana — there's no
   separate "now go configure a scrape target" step.

4. **Infra and app changes are separated in the same pipeline file**
   via path filters and commit-message tags (`[infra]`,
   `[monitoring]`), so a routine app deploy can't accidentally
   re-plan the cluster, and a Terraform change requires an explicit
   manual approval gate (`environment: aks-infra-production`) before
   `apply` runs.

## Local verification (no Azure account needed)

The app itself runs and serves real metrics without any cluster:

```bash
cd app
pip install -r requirements.txt
APP_VERSION=1.0.0 PORT=8080 python3 app.py

# in another terminal
curl localhost:8080/health
curl localhost:8080/metrics
```

The Terraform config's structure can be checked without cloud
credentials via `terraform validate` (needs `terraform init` first,
which needs network access to the registry) or a static HCL parser —
this repo's config has been checked with
[`terraform-config-inspect`](https://github.com/hashicorp/terraform-config-inspect)
and parses cleanly with no diagnostics.

## Deploying it for real

```bash
# 1. Provision infrastructure
cd terraform
cp terraform.tfvars.example terraform.tfvars   # edit as needed
terraform init
terraform plan
terraform apply

# 2. Wire up Azure DevOps
#    - Create a service connection to your Azure subscription
#    - Create a Kubernetes service connection to the new AKS cluster
#    - Set pipeline variables: azureSubscription, acrName,
#      aksClusterName, aksResourceGroup, kubernetesServiceConnection
#    - Point a new pipeline at pipelines/azure-pipelines.yml

# 3. Push to main
#    Build -> Test -> Push image -> Deploy to AKS runs automatically.
#    Commit with "[monitoring]" in the message (or trigger manually)
#    to also install/upgrade the Prometheus/Grafana stack.
```

## What I'd say about this in an interview

- **Why Terraform manages the AKS cluster but not what's inside it:**
  cluster-level infra (node pools, networking, ACR access) changes
  rarely and needs plan/apply discipline; workload manifests change
  on every commit and need a fast, low-ceremony `kubectl apply` loop.
  Mixing those into one Terraform apply would slow down normal app
  deploys for no benefit.
- **Why a manual approval gate on `TerraformApply` but not on
  `DeployToAKS`:** infra changes can affect cost and availability for
  everything running on the cluster; a bad app deploy only affects
  one Deployment and rolls back the same way the self-healing
  pipeline project does — pointing back at a known-good image tag.
- **Where I'd extend it next:** add `terraform plan` output as a PR
  comment (via a service like Atlantis or a custom pipeline step) so
  infra changes get reviewed in context before the approval gate,
  and add a `HorizontalPodAutoscaler` driven by the
  `demo_app_requests_total` metric now that it's already flowing into
  Prometheus.
