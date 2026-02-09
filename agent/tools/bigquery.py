import json
from typing import Any

from google.cloud import bigquery

from ..config import config


def get_bigquery_client() -> bigquery.Client:
    """Get a configured BigQuery client."""
    return bigquery.Client(project=config.project_id)


def bigquery_job_details_tool(job_id: str) -> dict[str, Any]:
    """Retrieve details of a BigQuery job.

    Args:
        job_id (str): The ID of the BigQuery job.

    Returns:
        Dict[str, Any]: Job details including query and error information.
    """
    client = get_bigquery_client()
    try:
        job = client.get_job(job_id)
        query = job.query if isinstance(job, bigquery.QueryJob) else "N/A"
        errors = job.error_result

        return {
            "query": query,
            "status": job.state,
            "error": errors["message"] if errors else None,
            "created": job.created.isoformat() if job.created else None,
            "started": job.started.isoformat() if job.started else None,
            "ended": job.ended.isoformat() if job.ended else None,
        }
    except Exception as e:
        return {"error": f"Error getting job details: {e}"}


def get_udf_sp_tool(
    dataset_id: str, routine_type: str | None = None
) -> str:  # routine_type="PROCEDURE"
    """Retrieve UDFs and Stored Procedures from a BigQuery dataset.

    Args:
        dataset_id (str): The dataset ID to search.
        routine_type (Optional[str]): Filter by routine type ('FUNCTION' or
          'PROCEDURE').

    Returns:
        str: JSON string containing routine information.
    """
    client = get_bigquery_client()

    query = f"""
        SELECT
            routine_name,
            routine_type,
            routine_body,
            specific_name,
            ddl,
            routine_definition,
            created,
            last_altered
        FROM `{config.project_id}.{dataset_id}.INFORMATION_SCHEMA.ROUTINES`
        {f"WHERE routine_type = '{routine_type}'" if routine_type else ""}
        ORDER BY routine_type, routine_name
    """

    try:
        query_job = client.query(query)
        results = query_job.result()
        routine_info_list = [dict(row.items()) for row in results]

        if not routine_info_list:
            return json.dumps(
                {
                    "message": (
                        f"No {'UDFs' if routine_type == 'FUNCTION' else 'Stored Procedures' if routine_type == 'PROCEDURE' else 'routines'} found"
                        f" in dataset '{dataset_id}'."
                    )
                },
                indent=2,
            )

        return json.dumps(routine_info_list, indent=2, default=str)

    except Exception as e:
        return json.dumps(
            {"error": (f"Error retrieving routines from dataset '{dataset_id}': {e}")},
            indent=2,
        )


def validate_table_data(
    dataset_id: str, table_id: str, rules: list[dict[str, Any]]
) -> dict[str, Any]:
    """Validate data in a BigQuery table against specified rules.

    Args:
        dataset_id (str): The dataset ID.
        table_id (str): The table ID.
        rules (List[Dict[str, Any]]): List of validation rules.

    Returns:
        Dict[str, Any]: Validation results.
    """
    client = get_bigquery_client()
    validation_results = []

    for rule in rules:
        try:
            column = rule["column"]
            rule_type = rule["type"]
            value = rule.get("value")

            if rule_type == "not_null":
                query = f"""
                    SELECT COUNT(*) as null_count
                    FROM `{config.project_id}.{dataset_id}.{table_id}`
                    WHERE {column} IS NULL
                """
            elif rule_type == "unique":
                query = f"""
                    SELECT {column}, COUNT(*) as count
                    FROM `{config.project_id}.{dataset_id}.{table_id}`
                    GROUP BY {column}
                    HAVING COUNT(*) > 1
                """
            elif rule_type == "value":
                query = f"""
                    SELECT COUNT(*) as invalid_count
                    FROM `{config.project_id}.{dataset_id}.{table_id}`
                    WHERE {column} != {value}
                """
            else:
                validation_results.append(
                    {
                        "rule": rule,
                        "status": "error",
                        "message": f"Unknown rule type: {rule_type}",
                    }
                )
                continue

            query_job = client.query(query)
            results = query_job.result()
            row = next(iter(results))

            validation_results.append(
                {
                    "rule": rule,
                    "status": "pass" if row[0] == 0 else "fail",
                    "details": dict(row.items()),
                }
            )

        except Exception as e:
            validation_results.append({"rule": rule, "status": "error", "message": str(e)})

    return {
        "dataset": dataset_id,
        "table": table_id,
        "validations": validation_results,
    }


def sample_table_data_tool(
    dataset_id: str,
    table_id: str,
    sample_size: int = 10,
    random_seed: int | None = None,
) -> str:
    """Sample data from a BigQuery table using RAND() function.

    Args:
        dataset_id (str): The dataset ID.
        table_id (str): The table ID.
        sample_size (int): Number of rows to sample. Defaults to 10.
        random_seed (Optional[int]): Seed for random sampling. If provided,
          ensures reproducible results.

    Returns:
        str: JSON string containing sampled data.
    """
    try:
        client = get_bigquery_client()

        # Build the query with optional random seed
        seed_clause = f"SET @seed = {random_seed};" if random_seed is not None else ""
        query = f"""
            {seed_clause}
            SELECT *
            FROM `{config.project_id}.{dataset_id}.{table_id}`
            ORDER BY {"RAND(@seed)" if random_seed is not None else "RAND()"}
            LIMIT {sample_size}
        """

        query_job = client.query(query)
        results = query_job.result()

        # Convert results to list of dictionaries
        sample_data = [dict(row.items()) for row in results]

        return json.dumps(
            {
                "status": "success",
                "dataset": dataset_id,
                "table": table_id,
                "sample_size": sample_size,
                "random_seed": random_seed,
                "data": sample_data,
            },
            indent=2,
            default=str,
        )

    except Exception as e:
        return json.dumps({"status": "error", "error": str(e)}, indent=2)


def _identify_layer(dataset_id: str, table_id: str | None = None) -> str:
    """Identify data layer based on naming patterns.

    Args:
        dataset_id (str): The dataset ID.
        table_id (Optional[str]): The table ID (optional).

    Returns:
        str: Layer name (bronze, silver, gold, medallion, or unknown).
    """
    name_to_check = (dataset_id + "." + table_id).lower() if table_id else dataset_id.lower()

    if any(pattern in name_to_check for pattern in ["bronze"]):
        return "bronze"
    elif any(pattern in name_to_check for pattern in ["silver", "prata"]):
        return "silver"
    elif any(pattern in name_to_check for pattern in ["gold", "ouro"]):
        return "gold"
    else:
        return "unknown"


def list_datasets_tool() -> str:
    """List all datasets in the BigQuery project.

    Returns:
        str: JSON string containing list of datasets with layer identification.
    """
    try:
        client = get_bigquery_client()
        datasets = list(client.list_datasets())

        datasets_info = []
        for dataset in datasets:
            layer = _identify_layer(dataset.dataset_id)
            datasets_info.append(
                {
                    "dataset_id": dataset.dataset_id,
                    "project": dataset.project,
                    "layer": layer,
                }
            )

        return json.dumps(
            {
                "status": "success",
                "project_id": config.project_id,
                "total_datasets": len(datasets_info),
                "datasets": datasets_info,
            },
            indent=2,
            default=str,
        )

    except Exception as e:
        return json.dumps({"status": "error", "error": str(e)}, indent=2)


def list_tables_tool(dataset_id: str) -> str:
    """List all tables in a BigQuery dataset.

    Args:
        dataset_id (str): The dataset ID.

    Returns:
        str: JSON string containing list of tables with layer identification.
    """
    try:
        client = get_bigquery_client()
        dataset_ref = client.dataset(dataset_id)
        tables = list(client.list_tables(dataset_ref))

        tables_info = []
        for table in tables:
            layer = _identify_layer(dataset_id, table.table_id)
            tables_info.append(
                {
                    "table_id": table.table_id,
                    "table_type": table.table_type,
                    "layer": layer,
                }
            )

        dataset_layer = _identify_layer(dataset_id)

        return json.dumps(
            {
                "status": "success",
                "project_id": config.project_id,
                "dataset_id": dataset_id,
                "dataset_layer": dataset_layer,
                "total_tables": len(tables_info),
                "tables": tables_info,
            },
            indent=2,
            default=str,
        )

    except Exception as e:
        return json.dumps(
            {
                "status": "error",
                "error": f"Error listing tables in dataset '{dataset_id}': {e}",
            },
            indent=2,
        )


def list_layers_tool(layer: str | None = None) -> str:
    """List datasets and tables organized by data layers (bronze, silver, gold/medalhão).

    Args:
        layer (Optional[str]): Filter by specific layer ('bronze', 'silver', 'gold',
          'medalhao', or None for all).

    Returns:
        str: JSON string containing datasets and tables organized by layers.
    """
    try:
        client = get_bigquery_client()
        datasets = list(client.list_datasets())

        layers_data: dict[str, dict[str, Any]] = {
            "bronze": {"datasets": []},
            "silver": {"datasets": []},
            "gold": {"datasets": []},
            "medalhao": {"datasets": []},
            "unknown": {"datasets": []},
        }

        for dataset in datasets:
            dataset_layer = _identify_layer(dataset.dataset_id)

            # Filter by layer if specified
            if layer and dataset_layer != layer.lower():
                continue

            # Get tables for this dataset
            dataset_ref = client.dataset(dataset.dataset_id)
            tables = list(client.list_tables(dataset_ref))

            tables_info = []
            for table in tables:
                table_layer = _identify_layer(dataset.dataset_id, table.table_id)
                tables_info.append(
                    {
                        "table_id": table.table_id,
                        "table_type": table.table_type,
                        "layer": table_layer,
                    }
                )

            layers_data[dataset_layer]["datasets"].append(
                {
                    "dataset_id": dataset.dataset_id,
                    "project": dataset.project,
                    "total_tables": len(tables_info),
                    "tables": tables_info,
                }
            )

        # Remove empty layers if filtering
        if layer:
            filtered_data = {layer.lower(): layers_data.get(layer.lower(), {"datasets": []})}
            layers_data = filtered_data

        # Count totals
        total_datasets = sum(len(data["datasets"]) for data in layers_data.values())
        total_tables = sum(
            sum(ds["total_tables"] for ds in data["datasets"]) for data in layers_data.values()
        )

        return json.dumps(
            {
                "status": "success",
                "project_id": config.project_id,
                "filter": layer,
                "total_datasets": total_datasets,
                "total_tables": total_tables,
                "layers": layers_data,
            },
            indent=2,
            default=str,
        )

    except Exception as e:
        return json.dumps({"status": "error", "error": str(e)}, indent=2)
