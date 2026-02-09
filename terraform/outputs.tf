# Outputs - Informações úteis após o terraform apply

output "bucket_name" {
  description = "Nome do bucket Data Lake"
  value       = google_storage_bucket.data_lake.name
}

output "bucket_url" {
  description = "URL do bucket"
  value       = google_storage_bucket.data_lake.url
}

output "datasets" {
  description = "Datasets criados"
  value = {
    bronze = google_bigquery_dataset.bronze_test.dataset_id
    silver = google_bigquery_dataset.silver_test.dataset_id
    gold   = google_bigquery_dataset.gold_test.dataset_id
  }
}

output "external_tables" {
  description = "External tables criadas (Landing → Bronze)"
  value = {
    sales     = "${google_bigquery_table.external_sales.dataset_id}.${google_bigquery_table.external_sales.table_id}"
    customers = "${google_bigquery_table.external_customers.dataset_id}.${google_bigquery_table.external_customers.table_id}"
  }
}

output "bronze_tables" {
  description = "Tabelas Bronze"
  value = [
    "bronze_test.customers",
    "bronze_test.orders",
    "bronze_test.bronze_sales",
    "bronze_test.raw_sales_external",
    "bronze_test.raw_customers_external"
  ]
}

output "silver_tables" {
  description = "Tabelas Silver"
  value = [
    "silver_test.customer_summary",
    "silver_test.clean_sales"
  ]
}

output "gold_tables" {
  description = "Tabelas Gold"
  value = [
    "gold_test.monthly_sales",
    "gold_test.sales_analytics"
  ]
}

output "data_flow" {
  description = "Fluxo de dados da arquitetura"
  value = <<-EOT
  
  📊 ARQUITETURA MEDALLION
  
  1. Landing Zone (GCS):
     gs://${google_storage_bucket.data_lake.name}/landing/
     ├── sales_data.csv
     └── customers_data.csv
  
  2. Bronze Layer (BigQuery):
     - External Tables leem CSVs
     - Ingestão para tabelas nativas
     - Dados brutos preservados
  
  3. Silver Layer (BigQuery):
     - Limpeza e validação
     - Enriquecimento de dados
     - Tabelas: clean_sales, customer_summary
  
  4. Gold Layer (BigQuery):
     - Agregações e métricas
     - Dados prontos para BI
     - Tabelas: sales_analytics, monthly_sales
  
  🧪 Teste no Streamlit:
  - "Liste os arquivos do bucket"
  - "Mostre dados da tabela bronze_sales"
  - "Mostre o sales_analytics da gold layer"
  - "Qual é a arquitetura medallion?"
  EOT
}
