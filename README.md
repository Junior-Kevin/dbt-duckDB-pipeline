# dbt Data Pipeline Projects

This repository contains two separate dbt learning projects:

- [DuckDB analytics project](./analytics/README.md) — the original Fusion/Jaffle Shop sandbox.
- [SQL Server retail pipeline](./sqlserver_dbt/README.md) — the Blue Canopy Retail Analytics pipeline, including silver/gold models, SCD Type 2 history, tests, and a Windows orchestration script.

The projects have independent dbt project files, dependencies, and connection profiles. The SQL Server project’s local profile, virtual environment, build output, and logs are intentionally excluded from version control.