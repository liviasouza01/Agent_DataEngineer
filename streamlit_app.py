"""Interface Streamlit para interagir com o Data Engineering Agent usando ADK."""

import asyncio
import json
import os
from pathlib import Path

import streamlit as st
from dotenv import load_dotenv
from google.adk.runners import InMemoryRunner
from google.genai.types import Part, UserContent

from agent import root_agent

# Configuração da página
st.set_page_config(
    page_title="GCP Data Engineering Agent",
    page_icon="🤖",
    layout="wide",
    initial_sidebar_state="expanded",
)

# Carregar .env se existir
env_path = Path(__file__).parent / ".env"
if env_path.exists():
    load_dotenv(env_path)


def init_session_state():
    """Inicializa o estado da sessão."""
    if "messages" not in st.session_state:
        st.session_state.messages = []
    if "adk_runner" not in st.session_state:
        st.session_state.adk_runner = InMemoryRunner(
            app_name="data_engineering_agent",
            agent=root_agent
        )


def setup_credentials():
    """Configura as credenciais na sidebar."""
    st.sidebar.title("⚙️ Configuração")
    
    with st.sidebar.expander("🔐 Credenciais GCP", expanded=True):
        project_id = st.text_input(
            "Project ID",
            value=os.getenv("GOOGLE_CLOUD_PROJECT", ""),
            help="ID do projeto GCP"
        )
        location = st.text_input(
            "Location",
            value=os.getenv("GOOGLE_CLOUD_LOCATION", "us-central1"),
            help="Região do GCP"
        )
        
        if st.button("💾 Salvar Configuração"):
            if project_id and location:
                os.environ["GOOGLE_CLOUD_PROJECT"] = project_id
                os.environ["GOOGLE_CLOUD_LOCATION"] = location
                st.success("✅ Configuração salva!")
            else:
                st.error("⚠️ Project ID e Location são obrigatórios")
    
    return project_id, location


def show_available_tools():
    """Mostra as ferramentas disponíveis na sidebar."""
    with st.sidebar.expander("🛠️ Ferramentas Disponíveis", expanded=False):
        st.markdown("""
        ### 📊 BigQuery
        - Listar datasets e tabelas
        - Ver arquitetura medallion (bronze/silver/gold)
        - Listar stored procedures e UDFs
        - Amostrar dados de tabelas
        - Executar queries
        
        ### 🔄 Dataform
        - Criar/editar arquivos SQLX
        - Compilar pipeline
        - Executar transformações
        - Ver logs de execução
        - Buscar/ler/deletar arquivos
        
        ### ☁️ Storage (GCS)
        - Validar existência de buckets
        - Listar arquivos em buckets
        - Ler conteúdo de arquivos
        - Verificar arquivos específicos
        """)


def show_example_queries():
    """Mostra exemplos de perguntas na sidebar."""
    with st.sidebar.expander("💡 Exemplos de Perguntas", expanded=True):
        st.markdown("### 📊 BigQuery")
        bq_examples = [
            "Liste todos os datasets do projeto",
            "Mostre as tabelas do dataset bronze_test",
            "Qual é a arquitetura medallion do projeto?",
            "Liste as stored procedures do silver_test",
            "Mostre 5 linhas da tabela customers",
            "Liste as UDFs do bronze_test",
        ]
        
        for example in bq_examples:
            if st.button(f"📝 {example}", key=example, use_container_width=True):
                return example
        
        st.divider()
        st.markdown("### 🔄 Dataform")
        dataform_examples = [
            "Compile o pipeline Dataform",
            "Liste os arquivos do repositório Dataform",
            "Crie uma transformação para agregar vendas por cliente",
            "Mostre os logs de execução do Dataform",
        ]
        
        for example in dataform_examples:
            if st.button(f"🔧 {example}", key=example, use_container_width=True):
                return example
        
        st.divider()
        st.markdown("### 📦 Storage (Landing Zone)")
        storage_examples = [
            "Liste os arquivos do bucket",
            "Leia o arquivo landing/sales_data.csv",
            "Mostre a estrutura de diretórios do data lake",
        ]
        
        for example in storage_examples:
            if st.button(f"☁️ {example}", key=example, use_container_width=True):
                return example
    
    return None


async def get_agent_response(user_message: str):
    """Obtém resposta usando o ADK Orchestrator."""
    try:
        runner = st.session_state.adk_runner
        
        # Criar ou obter sessão
        if "adk_session" not in st.session_state:
            session = await runner.session_service.create_session(
                app_name=runner.app_name, 
                user_id="streamlit_user"
            )
            st.session_state.adk_session = session
        else:
            session = st.session_state.adk_session
        
        # Criar conteúdo do usuário
        user_content = UserContent(parts=[Part(text=user_message)])
        
        # Executar agente e coletar resposta
        response_text = ""
        async for event in runner.run_async(
            user_id=session.user_id,
            session_id=session.id,
            new_message=user_content,
        ):
            if event.content and event.content.parts:
                for part in event.content.parts:
                    if hasattr(part, "text") and part.text:
                        response_text += part.text
        
        return response_text if response_text else "❌ Nenhuma resposta recebida do agente."
    
    except Exception as e:
        return f"❌ Erro ao processar: {str(e)}"


def main():
    """Função principal do app."""
    init_session_state()
    
    # Título
    st.title("🤖 GCP Data Engineering Agent")
    st.markdown("*Converse com seu agente de engenharia de dados em linguagem natural*")
    
    # Sidebar
    project_id, location = setup_credentials()
    show_available_tools()
    example_query = show_example_queries()
    
    # Verificar credenciais
    if not project_id:
        st.warning("⚠️ Configure as credenciais na barra lateral para começar")
        return
    
    # Botão para limpar histórico
    col1, col2, col3 = st.columns([1, 1, 4])
    with col1:
        if st.button("🗑️ Limpar Chat"):
            st.session_state.messages = []
            st.rerun()
    with col2:
        st.markdown(f"**Projeto:** `{project_id}`")
    
    st.divider()
    
    # Área de chat
    chat_container = st.container()
    
    # Exibir mensagens do histórico
    with chat_container:
        for message in st.session_state.messages:
            with st.chat_message(message["role"]):
                st.markdown(message["content"])
    
    # Input do usuário (se exemplo foi clicado, usar ele)
    user_input = example_query if example_query else None
    
    # Chat input
    if prompt := (user_input or st.chat_input("Digite sua pergunta...")):
        # Adicionar mensagem do usuário
        st.session_state.messages.append({"role": "user", "content": prompt})
        
        # Exibir mensagem do usuário
        with chat_container:
            with st.chat_message("user"):
                st.markdown(prompt)
            
            # Exibir resposta do agente com spinner
            with st.chat_message("assistant"):
                with st.spinner("🤔 Processando..."):
                    response = asyncio.run(get_agent_response(prompt))
                st.markdown(response)
        
        # Adicionar resposta ao histórico
        st.session_state.messages.append({"role": "assistant", "content": response})
        
        # Forçar atualização da página se foi um exemplo
        if example_query:
            st.rerun()


if __name__ == "__main__":
    main()
