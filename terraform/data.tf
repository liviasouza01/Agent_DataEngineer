# Dados fake para popular as tabelas do projeto

# Inserir dados na tabela de clientes (Bronze Layer)
resource "google_bigquery_job" "load_customers" {
  job_id = "load_customers_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_table.bronze_customers.project}.${google_bigquery_table.bronze_customers.dataset_id}.${google_bigquery_table.bronze_customers.table_id}` AS
      SELECT * FROM UNNEST([
        STRUCT(1 AS customer_id, 'João Silva' AS name, 'joao.silva@example.com' AS email, CURRENT_TIMESTAMP() AS created_at, 'active' AS status),
        (2, 'Maria Santos', 'maria.santos@example.com', CURRENT_TIMESTAMP(), 'active'),
        (3, 'Pedro Oliveira', 'pedro.oliveira@example.com', CURRENT_TIMESTAMP(), 'inactive'),
        (4, 'Ana Costa', 'ana.costa@example.com', CURRENT_TIMESTAMP(), 'active'),
        (5, 'Carlos Souza', 'carlos.souza@example.com', CURRENT_TIMESTAMP(), 'active'),
        (6, 'Julia Mendes', 'julia.mendes@example.com', CURRENT_TIMESTAMP(), 'active'),
        (7, 'Ricardo Alves', 'ricardo.alves@example.com', CURRENT_TIMESTAMP(), 'active'),
        (8, 'Fernanda Lima', 'fernanda.lima@example.com', CURRENT_TIMESTAMP(), 'inactive'),
        (9, 'Bruno Rocha', 'bruno.rocha@example.com', CURRENT_TIMESTAMP(), 'active'),
        (10, 'Camila Martins', 'camila.martins@example.com', CURRENT_TIMESTAMP(), 'active')
      ])
    SQL

    use_legacy_sql = false
  }
}

# Inserir dados na tabela de pedidos (Bronze Layer)
resource "google_bigquery_job" "load_orders" {
  job_id = "load_orders_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.${google_bigquery_table.bronze_orders.table_id}` AS
      SELECT * FROM UNNEST([
        STRUCT(101 AS order_id, 1 AS customer_id, 'Notebook' AS product_name, 1 AS quantity, 2500.00 AS price, DATE('2024-01-15') AS order_date),
        (102, 1, 'Mouse', 2, 50.00, DATE('2024-01-15')),
        (103, 2, 'Teclado', 1, 150.00, DATE('2024-01-20')),
        (104, 2, 'Monitor', 1, 800.00, DATE('2024-01-20')),
        (105, 3, 'Webcam', 1, 200.00, DATE('2024-02-01')),
        (106, 4, 'Headset', 2, 300.00, DATE('2024-02-10')),
        (107, 4, 'Microfone', 1, 180.00, DATE('2024-02-10')),
        (108, 5, 'Tablet', 1, 1200.00, DATE('2024-02-15')),
        (109, 1, 'SSD', 1, 400.00, DATE('2024-02-20')),
        (110, 2, 'RAM', 2, 600.00, DATE('2024-02-25')),
        (111, 6, 'Impressora', 1, 450.00, DATE('2024-03-01')),
        (112, 7, 'Scanner', 1, 350.00, DATE('2024-03-05')),
        (113, 8, 'Roteador', 2, 280.00, DATE('2024-03-10')),
        (114, 9, 'Switch', 1, 520.00, DATE('2024-03-12')),
        (115, 10, 'Notebook', 1, 3200.00, DATE('2024-03-15'))
      ])
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_job.load_customers]
}

# Criar tabela agregada na Silver Layer
resource "google_bigquery_job" "create_customer_summary" {
  job_id = "create_customer_summary_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_table.silver_customer_summary.project}.${google_bigquery_table.silver_customer_summary.dataset_id}.${google_bigquery_table.silver_customer_summary.table_id}` AS
      SELECT
        c.customer_id,
        c.name,
        c.email,
        c.status,
        COUNT(o.order_id) as total_orders,
        COALESCE(SUM(o.price * o.quantity), 0) as total_spent,
        MAX(o.order_date) as last_order_date,
        CURRENT_TIMESTAMP() as updated_at
      FROM `${google_bigquery_table.bronze_customers.project}.${google_bigquery_table.bronze_customers.dataset_id}.${google_bigquery_table.bronze_customers.table_id}` c
      LEFT JOIN `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.${google_bigquery_table.bronze_orders.table_id}` o
        ON c.customer_id = o.customer_id
      GROUP BY c.customer_id, c.name, c.email, c.status
    SQL

    use_legacy_sql = false
  }

  depends_on = [
    google_bigquery_job.load_customers,
    google_bigquery_job.load_orders
  ]
}

# Criar análise mensal na Gold Layer
resource "google_bigquery_job" "create_monthly_sales" {
  job_id = "create_monthly_sales_${formatdate("YYYYMMDDhhmmss", timestamp())}"

  query {
    query = <<-SQL
      CREATE OR REPLACE TABLE `${google_bigquery_table.gold_monthly_sales.project}.${google_bigquery_table.gold_monthly_sales.dataset_id}.${google_bigquery_table.gold_monthly_sales.table_id}` AS
      SELECT
        FORMAT_DATE('%Y-%m', o.order_date) as month,
        COUNT(DISTINCT o.order_id) as total_orders,
        COUNT(DISTINCT o.customer_id) as unique_customers,
        SUM(o.price * o.quantity) as total_revenue,
        AVG(o.price * o.quantity) as avg_order_value,
        CURRENT_TIMESTAMP() as updated_at
      FROM `${google_bigquery_table.bronze_orders.project}.${google_bigquery_table.bronze_orders.dataset_id}.${google_bigquery_table.bronze_orders.table_id}` o
      GROUP BY month
      ORDER BY month DESC
    SQL

    use_legacy_sql = false
  }

  depends_on = [google_bigquery_job.load_orders]
}
