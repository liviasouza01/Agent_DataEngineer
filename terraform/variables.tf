variable "project_id" {
  description = "ID do projeto GCP"
  type        = string
  default     = "original-spider-426819-u9"
}

variable "region" {
  description = "Região do GCP"
  type        = string
  default     = "us-central1"
}

variable "location" {
  description = "Localização do BigQuery (US, EU, etc)"
  type        = string
  default     = "US"
}

# Exigido < 60 dias quando billing não está habilitado no projeto
variable "default_table_expiration_ms" {
  description = "Expiração padrão das tabelas em ms (30 dias)"
  type        = number
  default     = 2592000000
}
