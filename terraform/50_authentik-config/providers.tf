terraform {
  required_version = ">= 1.11"

  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = "~> 2026.5.2"
    }
    restful = {
      source  = "magodo/restful"
      version = "~> 0.26"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.10"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "authentik" {
  url   = var.authentik_url
  token = var.authentik_token
}

provider "restful" {
  base_url = var.authentik_url

  security = {
    http = {
      token = {
        token = var.authentik_token
      }
    }
  }
}

provider "vault" {
  address = coalesce(var.bao_address, local.apps[local.openbao_app].url)

  auth_login {
    path = "auth/kubernetes/login"
    parameters = {
      role = var.bao_role
      jwt  = var.bao_jwt
    }
  }
}
