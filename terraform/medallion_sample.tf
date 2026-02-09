# External Tables - Leitura de dados do bucket gcp-adk-storage (us-central1)

# Tabela externa para sample_data (gcp-adk-storage → Bronze)
resource "google_bigquery_table" "external_sample_data" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id   = "raw_sample_external"
  
  external_data_configuration {
    autodetect    = true
    source_format = "CSV"
    
    csv_options {
      quote             = "\""
      skip_leading_rows = 1
    }
    
    source_uris = [
      "gs://gcp-adk-storage/data/sample_data.csv"
    ]
  }
}

# Tabela nativa Bronze para persistência (necessária para o Dataform ler)
resource "google_bigquery_table" "bronze_sample_native" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id   = "bronze_sample"
  deletion_protection = false

  labels = {
    environment = "test"
    layer       = "bronze"
  }
}

# Job: Ingestão do Bucket para Bronze Nativa
resource "google_bigquery_job" "ingest_bronze_sample" {
  job_id = "ingest_bronze_sample_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_dataset.bronze_test.project}.${google_bigquery_dataset.bronze_test.dataset_id}.bronze_sample` AS
      SELECT
        *,
        CURRENT_TIMESTAMP() as ingested_at
      FROM `${google_bigquery_dataset.bronze_test.project}.${google_bigquery_dataset.bronze_test.dataset_id}.raw_sample_external`
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_table.external_sample_data]
}
