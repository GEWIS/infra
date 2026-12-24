variable "state_passphrase" {
  description = "Passphrase the state encryption key is derived from (PBKDF2, minimum 16 characters). Exported from secrets/tofu.yaml by .envrc; never set it by hand."
  type        = string
  sensitive   = true
}

variable "authentik_url" {
  description = "authentik base URL. It is part of every OIDC issuer authentik hands out, names the brand, and is where the API is called."
  type        = string
  default     = "https://sso.gewis.nl"
}

variable "authentik_token" {
  description = "API token of the authentik service account terraform, from the authentik-terraform Secret. Exported by .envrc."
  type        = string
  sensitive   = true
}

variable "bao_address" {
  description = "OpenBao API address. Defaults to the url of apps/cbc/openbao.yaml."
  type        = string
  default     = null
}

variable "bao_role" {
  description = "OpenBao Kubernetes auth role to log in as."
  type        = string
  default     = "admin"
}

variable "bao_jwt" {
  description = "Kubernetes ServiceAccount token used to authenticate against OpenBao. Generate with: kubectl -n openbao create token openbao-admin."
  type        = string
  sensitive   = true
}
