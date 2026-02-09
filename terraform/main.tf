terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = "original-spider-426819-u9"
  region  = "us-central1"
}

# Dataset para dados de teste (bronze layer)
resource "google_bigquery_dataset" "bronze_test" {
  dataset_id                      = "bronze_test"
  friendly_name                   = "Bronze Test Dataset"
  description                     = "Dataset de teste para camada bronze"
  location                        = "us-central1"
  default_table_expiration_ms     = var.default_table_expiration_ms
  default_partition_expiration_ms = var.default_table_expiration_ms

  labels = {
    environment = "test"
    layer       = "bronze"
  }
}

# Dataset para dados processados (silver layer)
resource "google_bigquery_dataset" "silver_test" {
  dataset_id                      = "silver_test"
  friendly_name                   = "Silver Test Dataset"
  description                     = "Dataset de teste para camada silver"
  location                        = "us-central1"
  default_table_expiration_ms     = var.default_table_expiration_ms
  default_partition_expiration_ms = var.default_table_expiration_ms

  labels = {
    environment = "test"
    layer       = "silver"
  }
}

# Dataset para dados analíticos (gold layer)
resource "google_bigquery_dataset" "gold_test" {
  dataset_id                      = "gold_test"
  friendly_name                   = "Gold Test Dataset"
  description                     = "Dataset de teste para camada gold"
  location                        = "us-central1"
  default_table_expiration_ms     = var.default_table_expiration_ms
  default_partition_expiration_ms = var.default_table_expiration_ms

  labels = {
    environment = "test"
    layer       = "gold"
  }
}

# Tabela de clientes na camada bronze
resource "google_bigquery_table" "bronze_customers" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id   = "customers"

  schema = jsonencode([
    {
      name = "customer_id"
      type = "INTEGER"
      mode = "REQUIRED"
    },
    {
      name = "name"
      type = "STRING"
      mode = "REQUIRED"
    },
    {
      name = "email"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "created_at"
      type = "TIMESTAMP"
      mode = "REQUIRED"
    },
    {
      name = "status"
      type = "STRING"
      mode = "NULLABLE"
    }
  ])

  labels = {
    environment = "test"
    layer       = "bronze"
  }
}

# Tabela de pedidos na camada bronze
resource "google_bigquery_table" "bronze_orders" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id  = "orders"

  schema = jsonencode([
    {
      name = "order_id"
      type = "INTEGER"
      mode = "REQUIRED"
    },
    {
      name = "customer_id"
      type = "INTEGER"
      mode = "REQUIRED"
    },
    {
      name = "product_name"
      type = "STRING"
      mode = "REQUIRED"
    },
    {
      name = "quantity"
      type = "INTEGER"
      mode = "REQUIRED"
    },
    {
      name = "price"
      type = "FLOAT"
      mode = "REQUIRED"
    },
    {
      name = "order_date"
      type = "DATE"
      mode = "REQUIRED"
    }
  ])

  labels = {
    environment = "test"
    layer       = "bronze"
  }
}

# Tabela processada na camada silver
resource "google_bigquery_table" "silver_customer_summary" {
  dataset_id = google_bigquery_dataset.silver_test.dataset_id
  table_id   = "customer_summary"
  
  deletion_protection = false

  # schema = jsonencode([
  #   {
  #     name = "customer_id"
  #     type = "INTEGER"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "total_orders"
  #     type = "INTEGER"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "total_spent"
  #     type = "FLOAT"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "last_order_date"
  #     type = "DATE"
  #     mode = "NULLABLE"
  #   }
  # ])

  labels = {
    environment = "test"
    layer       = "silver"
  }
}

# Tabela analítica na camada gold
resource "google_bigquery_table" "gold_monthly_sales" {
  dataset_id = google_bigquery_dataset.gold_test.dataset_id
  table_id   = "monthly_sales"
  
  deletion_protection = false

  # schema = jsonencode([
  #   {
  #     name = "year_month"
  #     type = "STRING"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "total_revenue"
  #     type = "FLOAT"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "total_orders"
  #     type = "INTEGER"
  #     mode = "REQUIRED"
  #   },
  #   {
  #     name = "avg_order_value"
  #     type = "FLOAT"
  #     mode = "REQUIRED"
  #   }
  # ])

  labels = {
    environment = "test"
    layer       = "gold"
  }
}
