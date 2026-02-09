# Stored Procedure para processar dados da bronze para silver
resource "google_bigquery_routine" "process_customer_summary" {
  dataset_id   = google_bigquery_dataset.silver_test.dataset_id
  routine_id   = "process_customer_summary"
  routine_type = "PROCEDURE"
  language     = "SQL"

  definition_body = <<-SQL
    BEGIN
      CREATE OR REPLACE TABLE `${google_bigquery_table.silver_customer_summary.project}.${google_bigquery_table.silver_customer_summary.dataset_id}.${google_bigquery_table.silver_customer_summary.table_id}` AS
      SELECT 
        c.customer_id,
        COUNT(o.order_id) AS total_orders,
        COALESCE(SUM(o.price * o.quantity), 0) AS total_spent,
        MAX(o.order_date) AS last_order_date
      FROM `${google_bigquery_table.bronze_customers.project}.${google_bigquery_table.bronze_customers.dataset_id}.${google_bigquery_table.bronze_customers.table_id}` c
      LEFT JOIN `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.${google_bigquery_table.bronze_orders.table_id}` o
        ON c.customer_id = o.customer_id
      GROUP BY c.customer_id;
    END;
  SQL
}

# Stored Procedure para gerar relatório mensal (silver para gold)
resource "google_bigquery_routine" "generate_monthly_sales" {
  dataset_id   = google_bigquery_dataset.gold_test.dataset_id
  routine_id   = "generate_monthly_sales"
  routine_type = "PROCEDURE"
  language     = "SQL"

  definition_body = <<-SQL
    BEGIN
      CREATE OR REPLACE TABLE `${google_bigquery_table.gold_monthly_sales.project}.${google_bigquery_table.gold_monthly_sales.dataset_id}.${google_bigquery_table.gold_monthly_sales.table_id}` AS
      SELECT 
        FORMAT_DATE('%Y-%m', order_date) AS year_month,
        SUM(price * quantity) AS total_revenue,
        COUNT(DISTINCT order_id) AS total_orders,
        AVG(price * quantity) AS avg_order_value
      FROM `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.${google_bigquery_table.bronze_orders.table_id}`
      GROUP BY year_month
      ORDER BY year_month DESC;
    END;
  SQL
}

# UDF para calcular desconto
resource "google_bigquery_routine" "calculate_discount" {
  dataset_id     = google_bigquery_dataset.bronze_test.dataset_id
  routine_id     = "calculate_discount"
  routine_type   = "SCALAR_FUNCTION"
  language       = "SQL"
  return_type    = jsonencode({ typeKind = "FLOAT64" })

  arguments {
    name      = "total_amount"
    data_type = jsonencode({ typeKind = "FLOAT64" })
  }
  arguments {
    name      = "discount_percent"
    data_type = jsonencode({ typeKind = "FLOAT64" })
  }

  definition_body = "total_amount * (1 - discount_percent / 100)"
}
