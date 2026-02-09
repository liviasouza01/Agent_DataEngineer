# GCP Data Engineering Agent (ADK)

Sistema multi-agente para engenharia de dados no Google Cloud Platform usando BigQuery e Dataform.

## Visão Geral

Este projeto implementa um agente de IA especializado em:
- Gerenciamento de datasets BigQuery (arquitetura medallion: bronze, silver, gold)
- Exploração de stored procedures e UDFs
- Análise e amostragem de dados
- Geração de código Dataform SQLX para pipelines ELT

## Estrutura do Projeto

```
.
├── agent/                      # Core do sistema de agentes
│   ├── agent_orchestrator.py  # Agente principal
│   ├── config.py              # Configurações
│   └── tools/                 # Ferramentas BigQuery, Dataform, Storage
├── data_engineering_agent/    # Wrapper para compatibilidade
├── deployment/                # Scripts de deploy
│   ├── deploy.py             # Deploy para Vertex AI
│   └── test_deployment.py    # Teste do agente deployado
├── terraform/                 # Infraestrutura como código
│   ├── main.tf               # Datasets e tabelas
│   ├── stored_procedures.tf  # Procedures e UDFs
│   └── data.tf               # Dados de exemplo
└── pyproject.toml            # Dependências

```

## Pré-requisitos

- Python 3.12+
- [uv](https://github.com/astral-sh/uv) (gerenciador de pacotes)
- Terraform >= 1.0
- Google Cloud SDK
- Projeto GCP com billing habilitado

## Setup Rápido

### 1. Autenticação GCP

```bash
# Login
gcloud auth login
gcloud auth application-default login

# Configurar projeto
gcloud config set project YOUR_PROJECT_ID

# Configurar quota project (evita erros 403)
gcloud auth application-default set-quota-project YOUR_PROJECT_ID
```

### 2. Habilitar APIs

```bash
gcloud services enable bigquery.googleapis.com
gcloud services enable aiplatform.googleapis.com
gcloud services enable dataform.googleapis.com
```

### 3. Criar arquivo .env

```bash
cp .env.example .env
```

Edite o `.env` e configure com seus valores:

```env
GOOGLE_CLOUD_PROJECT=your-project-id
GOOGLE_CLOUD_LOCATION=us-central1
GOOGLE_CLOUD_STORAGE_BUCKET=your-bucket-name
GOOGLE_GENAI_USE_VERTEXAI=1
ROOT_AGENT_MODEL=gemini-2.0-flash-exp
```

### 4. Instalar dependências

```bash
uv sync --dev
```

## Criando o Dataset de Teste (Terraform)

O Terraform cria datasets BigQuery seguindo a arquitetura medallion:

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

**Recursos criados:**
- 3 datasets: `bronze_test`, `silver_test`, `gold_test`
- Tabelas: `customers`, `orders`, `customer_summary`, `monthly_sales`
- 2 Stored Procedures para processamento bronze→silver→gold
- 1 UDF para cálculo de descontos
- Dados de exemplo (5 clientes, 10 pedidos)

**Destruir recursos:**
```bash
terraform destroy
```

## Executando o Agente

### Deploy para Vertex AI

```bash
# Fazer deploy
uv run python deployment/deploy.py --create

# Listar agentes deployados
uv run python deployment/deploy.py --list

# Deletar agente
uv run python deployment/deploy.py --delete --resource_id=RESOURCE_ID
```

### Testar Agente Deployado

```bash
uv run python deployment/test_deployment.py \
  --resource_id=projects/PROJECT_NUM/locations/LOCATION/reasoningEngines/ID \
  --user_id=seu-nome
```

## Uso Programático

```python
from agent import root_agent
from google.adk.runners import InMemoryRunner
from google.genai.types import Part, UserContent

# Criar runner
runner = InMemoryRunner(agent=root_agent)

# Criar sessão
session = await runner.session_service.create_session(
    app_name=runner.app_name,
    user_id="test_user"
)

# Enviar mensagem ao agente
content = UserContent(parts=[Part(text="Liste os datasets")])
async for event in runner.run_async(
    user_id=session.user_id,
    session_id=session.id,
    new_message=content,
):
    if event.content.parts and event.content.parts[0].text:
        print(event.content.parts[0].text)
```

## Ferramentas Disponíveis

O agente tem acesso a:

### BigQuery
- `list_datasets_tool()` - Listar datasets
- `list_tables_tool(dataset_id)` - Listar tabelas
- `list_layers_tool(layer)` - Visualizar arquitetura medallion
- `get_udf_sp_tool(dataset_id, routine_type)` - Listar procedures/UDFs
- `sample_table_data_tool(dataset, table, size)` - Amostrar dados

### Dataform
- `write_file_to_dataform(content, path)` - Criar/editar SQLX
- `compile_dataform()` - Compilar pipeline
- `search_files_in_dataform(pattern)` - Buscar arquivos
- `read_file_from_dataform(path)` - Ler arquivo

### Cloud Storage
- `list_bucket_files_tool(bucket, prefix)` - Listar arquivos
- `read_gcs_file_tool(bucket, file)` - Ler arquivo

## Desenvolvimento

### Rodar linting

```bash
uv run ruff check agent/ deployment/
uv run ruff format --check agent/ deployment/
```

### Formatar código

```bash
uv run ruff format agent/ deployment/
```

### Type checking

```bash
uv run mypy agent/
```

## Troubleshooting

### Erro: "quota exceeded" ou "User does not have permission"

Execute:
```bash
gcloud auth application-default set-quota-project YOUR_PROJECT_ID
```

### Erro: "Billing has not been enabled"

1. Acesse https://console.cloud.google.com/billing
2. Vincule uma conta de billing ao projeto

### Erro: "Module not found: data_engineering_agent"

```bash
uv sync --dev
```

### Tabelas criadas mas sem dados

Os jobs do Terraform podem ter falhado. Verifique no BigQuery Console ou execute manualmente:

```sql
INSERT INTO `bronze_test.customers` (customer_id, name, email, created_at, status)
VALUES (1, 'João Silva', 'joao@example.com', CURRENT_TIMESTAMP(), 'active');
```

## Arquitetura

### Medallion Architecture

```
Bronze (Raw)        Silver (Processed)       Gold (Analytics)
├─ customers        ├─ customer_summary     ├─ monthly_sales
└─ orders           └─ [outras agregações]  └─ [KPIs]
```

### Fluxo de Dados

1. **Ingestão**: Dados brutos → bronze_test
2. **Transformação**: Stored procedure → silver_test
3. **Agregação**: Stored procedure → gold_test
4. **Consumo**: Dashboards, análises, ML

## Contribuindo

1. Crie uma branch: `git checkout -b feature/nova-funcionalidade`
2. Faça suas alterações
3. Commit: `git commit -m "feat: adiciona nova funcionalidade"`
4. Push: `git push origin feature/nova-funcionalidade`
5. Abra um Pull Request

## Licença

Copyright 2025 Google LLC - Apache License 2.0
