variable "project_name" {
  description = "Short name used as a prefix for all resource names."
  type        = string
  default     = "aksdemo"
}

variable "location" {
  description = "Azure region to deploy into."
  type        = string
  default     = "eastus"
}

variable "environment" {
  description = "Environment tag (dev/staging/prod)."
  type        = string
  default     = "dev"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the AKS cluster. Leave null to use AKS default."
  type        = string
  default     = null
}

variable "node_count" {
  description = "Initial number of nodes in the default node pool."
  type        = number
  default     = 2
}

variable "min_node_count" {
  description = "Minimum node count for cluster autoscaler."
  type        = number
  default     = 2
}

variable "max_node_count" {
  description = "Maximum node count for cluster autoscaler."
  type        = number
  default     = 5
}

variable "node_vm_size" {
  description = "VM size for AKS nodes."
  type        = string
  default     = "Standard_DS2_v2"
}

variable "acr_sku" {
  description = "SKU for the Azure Container Registry (Basic/Standard/Premium)."
  type        = string
  default     = "Standard"
}

variable "tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default = {
    project = "kubernetes-cicd-infra-automation"
    managed_by = "terraform"
  }
}
