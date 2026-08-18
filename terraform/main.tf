locals {
  resource_group_name = "rg-${var.project_name}-${var.environment}"
  cluster_name         = "aks-${var.project_name}-${var.environment}"
  acr_name             = replace("acr${var.project_name}${var.environment}", "-", "")
  log_analytics_name   = "log-${var.project_name}-${var.environment}"
}

# ---------------------------------------------------------------------------
# Resource group — everything below lives in here so the whole environment
# can be torn down with a single `terraform destroy`.
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = var.tags
}

# ---------------------------------------------------------------------------
# Log Analytics workspace — backs Container Insights, which is what feeds
# cluster/node/pod metrics up before Prometheus/Grafana are layered on top
# (see monitoring/ for the Helm values that do that layering).
# ---------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

# ---------------------------------------------------------------------------
# Azure Container Registry — pipeline pushes images here; AKS pulls from
# here via the managed identity role assignment below (no imagePullSecrets
# needed in the cluster).
# ---------------------------------------------------------------------------
resource "azurerm_container_registry" "main" {
  name                = local.acr_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.acr_sku
  admin_enabled       = false
  tags                = var.tags
}

# ---------------------------------------------------------------------------
# AKS cluster
# ---------------------------------------------------------------------------
resource "azurerm_kubernetes_cluster" "main" {
  name                = local.cluster_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  dns_prefix          = "${var.project_name}-${var.environment}"
  kubernetes_version  = var.kubernetes_version
  tags                = var.tags

  default_node_pool {
    name                = "system"
    node_count          = var.node_count
    vm_size             = var.node_vm_size
    auto_scaling_enabled = true
    min_count           = var.min_node_count
    max_count           = var.max_node_count
    os_disk_size_gb     = 60
    type                = "VirtualMachineScaleSets"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
  }

  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  }

  azure_policy_enabled = true

  lifecycle {
    ignore_changes = [
      default_node_pool[0].node_count, # let the autoscaler own this after apply
    ]
  }
}

# ---------------------------------------------------------------------------
# Grant the cluster's kubelet identity pull access to ACR — this is what
# lets AKS pull images without imagePullSecrets in the cluster.
# ---------------------------------------------------------------------------
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id          = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}
