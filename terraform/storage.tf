# Storage - Bucket com arquitetura Landing Zone → Medallion

# Criar bucket GCS
resource "google_storage_bucket" "data_lake" {
  name          = "${var.project_id}-data-lake"
  location      = "US"
  force_destroy = true

  uniform_bucket_level_access = true

  labels = {
    environment = "test"
    purpose     = "data-lake"
  }
}

# Arquivo CSV na Landing Zone
resource "google_storage_bucket_object" "landing_sales_data" {
  name   = "landing/sales_data.csv"
  bucket = google_storage_bucket.data_lake.name
  content = <<-CSV
order_id,customer_name,product,quantity,price,order_date
1001,João Silva,Notebook,1,2500.00,2024-01-15
1002,Maria Santos,Mouse,2,50.00,2024-01-16
1003,Pedro Oliveira,Teclado,1,150.00,2024-01-18
1004,Ana Costa,Monitor,1,800.00,2024-01-20
1005,Carlos Souza,Webcam,1,200.00,2024-01-22
1006,Julia Mendes,Headset,2,300.00,2024-01-25
1007,Ricardo Alves,SSD,1,400.00,2024-01-28
1008,Fernanda Lima,Tablet,1,1200.00,2024-02-01
1009,Bruno Rocha,RAM,2,600.00,2024-02-05
1010,Camila Martins,Impressora,1,450.00,2024-02-08
CSV
}

# Arquivo CSV de clientes na Landing Zone
resource "google_storage_bucket_object" "landing_customers_data" {
  name   = "landing/customers_data.csv"
  bucket = google_storage_bucket.data_lake.name
  content = <<-CSV
customer_id,customer_name,email,status,signup_date
1,João Silva,joao.silva@example.com,active,2023-06-15
2,Maria Santos,maria.santos@example.com,active,2023-07-20
3,Pedro Oliveira,pedro.oliveira@example.com,inactive,2023-08-10
4,Ana Costa,ana.costa@example.com,active,2023-09-05
5,Carlos Souza,carlos.souza@example.com,active,2023-10-12
6,Julia Mendes,julia.mendes@example.com,active,2023-11-18
7,Ricardo Alves,ricardo.alves@example.com,active,2023-12-01
8,Fernanda Lima,fernanda.lima@example.com,inactive,2024-01-10
9,Bruno Rocha,bruno.rocha@example.com,active,2024-01-22
10,Camila Martins,camila.martins@example.com,active,2024-02-01
CSV
}

# README para documentação
resource "google_storage_bucket_object" "readme" {
  name   = "README.md"
  bucket = google_storage_bucket.data_lake.name
  content = <<-MD
# Data Lake - Arquitetura Medallion

## Estrutura de Diretórios

```
gs://${var.project_id}-data-lake/
├── landing/          # Landing Zone - Dados brutos do source
│   ├── sales_data.csv
│   └── customers_data.csv
├── bronze/           # Bronze Layer - Dados ingeridos (BigQuery)
├── silver/           # Silver Layer - Dados limpos/transformados
└── gold/             # Gold Layer - Dados agregados para analytics
```

## Fluxo de Dados

1. **Landing Zone**: Arquivos CSV chegam aqui (upload manual ou automatizado)
2. **Bronze**: BigQuery lê CSV via External Table e ingere dados brutos
3. **Silver**: Transformações, limpeza, enriquecimento
4. **Gold**: Agregações, métricas, dados prontos para BI

## Como Funciona

### Landing → Bronze
```sql
-- BigQuery External Table lê CSV do landing/
CREATE EXTERNAL TABLE bronze_test.raw_sales
OPTIONS (
  format = 'CSV',
  uris = ['gs://${var.project_id}-data-lake/landing/sales_data.csv']
);
```

### Bronze → Silver
```sql
-- Transformação e limpeza
CREATE TABLE silver_test.clean_sales AS
SELECT * FROM bronze_test.raw_sales
WHERE price > 0 AND order_date IS NOT NULL;
```

### Silver → Gold
```sql
-- Agregações
CREATE TABLE gold_test.sales_summary AS
SELECT 
  DATE_TRUNC(order_date, MONTH) as month,
  COUNT(*) as total_orders,
  SUM(price * quantity) as revenue
FROM silver_test.clean_sales
GROUP BY month;
```

## Teste via Streamlit

- "Liste os arquivos do bucket"
- "Leia o arquivo landing/sales_data.csv"
- "Mostre dados da bronze layer"
- "Crie transformação silver a partir do bronze"
MD
}

# Placeholder para outras camadas (serão criados pelo pipeline)
resource "google_storage_bucket_object" "bronze_placeholder" {
  name    = "bronze/.gitkeep"
  bucket  = google_storage_bucket.data_lake.name
  content = "# Bronze layer - dados ingeridos do landing\n"
}

resource "google_storage_bucket_object" "silver_placeholder" {
  name    = "silver/.gitkeep"
  bucket  = google_storage_bucket.data_lake.name
  content = "# Silver layer - dados transformados\n"
}

resource "google_storage_bucket_object" "gold_placeholder" {
  name    = "gold/.gitkeep"
  bucket  = google_storage_bucket.data_lake.name
  content = "# Gold layer - dados agregados\n"
}
