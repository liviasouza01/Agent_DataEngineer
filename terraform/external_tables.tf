# External Tables - Leitura de dados da Landing Zone

# Tabela externa para sales_data (Landing → Bronze)
resource "google_bigquery_table" "external_sales" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id   = "raw_sales_external"
  
  external_data_configuration {
    autodetect    = true
    source_format = "CSV"
    
    csv_options {
      quote             = "\""
      skip_leading_rows = 1
    }
    
    source_uris = [
      "gs://${google_storage_bucket.data_lake.name}/landing/sales_data.csv"
    ]
  }
  
  schema = jsonencode([
    {
      name = "order_id"
      type = "INTEGER"
      mode = "NULLABLE"
    },
    {
      name = "customer_name"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "product"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "quantity"
      type = "INTEGER"
      mode = "NULLABLE"
    },
    {
      name = "price"
      type = "FLOAT"
      mode = "NULLABLE"
    },
    {
      name = "order_date"
      type = "DATE"
      mode = "NULLABLE"
    }
  ])
  
  depends_on = [google_storage_bucket_object.landing_sales_data]
}

# Tabela externa para customers_data (Landing → Bronze)
resource "google_bigquery_table" "external_customers" {
  dataset_id = google_bigquery_dataset.bronze_test.dataset_id
  table_id   = "raw_customers_external"
  
  external_data_configuration {
    autodetect    = true
    source_format = "CSV"
    
    csv_options {
      quote             = "\""
      skip_leading_rows = 1
    }
    
    source_uris = [
      "gs://${google_storage_bucket.data_lake.name}/landing/customers_data.csv"
    ]
  }
  
  schema = jsonencode([
    {
      name = "customer_id"
      type = "INTEGER"
      mode = "NULLABLE"
    },
    {
      name = "customer_name"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "email"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "status"
      type = "STRING"
      mode = "NULLABLE"
    },
    {
      name = "signup_date"
      type = "DATE"
      mode = "NULLABLE"
    }
  ])
  
  depends_on = [google_storage_bucket_object.landing_customers_data]
}

# Job: Ingestão Landing → Bronze (copia external table para tabela nativa)
resource "google_bigquery_job" "ingest_bronze_sales" {
  job_id = "ingest_bronze_sales_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.bronze_sales` AS
      SELECT
        order_id,
        customer_name,
        product AS product_name,
        quantity,
        price,
        order_date,
        CURRENT_TIMESTAMP() as ingested_at,
        'landing' as source_layer
      FROM `${google_bigquery_table.external_sales.project}.${google_bigquery_table.external_sales.dataset_id}.${google_bigquery_table.external_sales.table_id}`
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_table.external_sales]
}

# Job: Transformação Bronze → Silver
resource "google_bigquery_job" "transform_silver_sales" {
  job_id = "transform_silver_sales_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_dataset.silver_test.project}.${google_bigquery_dataset.silver_test.dataset_id}.clean_sales` AS
      SELECT
        order_id,
        customer_name,
        product_name,
        quantity,
        price,
        ROUND(price * quantity, 2) as total_amount,
        order_date,
        CASE 
          WHEN price * quantity > 1000 THEN 'high_value'
          WHEN price * quantity > 500 THEN 'medium_value'
          ELSE 'low_value'
        END as order_category,
        CURRENT_TIMESTAMP() as processed_at
      FROM `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.bronze_sales`
      WHERE price > 0 
        AND quantity > 0
        AND order_date IS NOT NULL
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_job.ingest_bronze_sales]
}

# Job: Agregação Silver → Gold
resource "google_bigquery_job" "aggregate_gold_sales" {
  job_id = "aggregate_gold_sales_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_dataset.gold_test.project}.${google_bigquery_dataset.gold_test.dataset_id}.sales_analytics` AS
      SELECT
        FORMAT_DATE('%Y-%m', order_date) as month,
        COUNT(DISTINCT order_id) as total_orders,
        COUNT(DISTINCT customer_name) as unique_customers,
        SUM(total_amount) as total_revenue,
        AVG(total_amount) as avg_order_value,
        MAX(total_amount) as max_order_value,
        COUNTIF(order_category = 'high_value') as high_value_orders,
        COUNTIF(order_category = 'medium_value') as medium_value_orders,
        COUNTIF(order_category = 'low_value') as low_value_orders,
        CURRENT_TIMESTAMP() as calculated_at
      FROM `${google_bigquery_dataset.silver_test.project}.${google_bigquery_dataset.silver_test.dataset_id}.clean_sales`
      GROUP BY month
      ORDER BY month DESC
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_job.transform_silver_sales]
}
