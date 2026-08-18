terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.100"
    }
  }

  # Remote state — uncomment and fill in once the storage account
  # exists. Left local by default so `terraform init` works out of
  # the box for a first run / demo.
  #
  # backend "azurerm" {
  #   resource_group_name  = "rg-tfstate"
  #   storage_account_name = "tfstateaksdemo"
  #   container_name       = "tfstate"
  #   key                  = "aks-cicd-demo.tfstate"
  # }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
