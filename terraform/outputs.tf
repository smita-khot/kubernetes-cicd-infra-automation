output "resource_group_name" {
  description = "Name of the resource group containing all provisioned resources."
  value       = azurerm_resource_group.main.name
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster — used by `az aks get-credentials` in the pipeline."
  value       = azurerm_kubernetes_cluster.main.name
}

output "acr_login_server" {
  description = "Login server for the container registry (e.g. acraksdemo.azurecr.io) — used to tag/push images."
  value       = azurerm_container_registry.main.login_server
}

output "acr_name" {
  description = "Name of the container registry."
  value       = azurerm_container_registry.main.name
}

output "kube_config_raw" {
  description = "Raw kubeconfig for the cluster. Sensitive — pull via `terraform output -raw kube_config_raw` when needed, don't print in CI logs."
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID backing Container Insights."
  value       = azurerm_log_analytics_workspace.main.id
}
