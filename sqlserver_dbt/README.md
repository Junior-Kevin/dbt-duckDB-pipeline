# Blue Canopy Retail Analytics

This dbt project rebuilds the transformation logic in the current SQL Server silver and gold procedures. It leaves the existing `bronze`, `silver`, and `gold` schemas intact and writes isolated development outputs to `dbt_dev_silver` and `dbt_dev_gold`.

## Architecture

1. **Bronze ingestion** remains the responsibility of `bronze.load_bronze_tables`. It loads the CSV files into SQL Server; dbt does not ingest files.
2. **Silver models** clean and standardize the bronze relations, apply the current business rules, and expose explicit dependencies with `source()` and `ref()`.
3. **Gold models** build dimensions, bridges, facts, and the date dimension from the dbt silver models.
4. **History models** retain the existing employee and product SCD Type 2 versions and provide a sales view that resolves the product version valid on each transaction date.

The project intentionally does not model bronze feeds that the current silver procedure does not transform. It also does not recreate legacy gold tables that are not produced by the current gold procedure.

## Setup

Use the project-local Python environment and project-local dbt profile:

```powershell
Set-Location .\sqlserver_dbt
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\dbt.exe debug --project-dir . --profiles-dir profiles
```

The local profile uses Windows authentication and targets the `Blue_canopy` database. Keep connection settings and credentials out of tracked project files.

## Run

Run the complete pipeline from PowerShell in the project directory:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\run_pipeline.ps1 -DataRoot 'D:\path\to\csv_files'
```

The execution-policy setting applies only to the current PowerShell process.
The runner loads bronze first, stops if the stored procedure reports an error, then runs `dbt build` (models plus data tests). It uses Windows authentication, prevents overlapping runs, and writes a timestamped log under `logs\orchestration`.
You may omit `-DataRoot` if you first set the `BLUE_CANOPY_DATA_ROOT` environment variable.

Useful options:

```powershell
.\run_pipeline.ps1 -DryRun
.\run_pipeline.ps1 -SkipBronzeLoad
.\run_pipeline.ps1 -DataRoot 'D:\path\to\csv_files'
```

`-SkipBronzeLoad` is useful when bronze has already been refreshed and you only want to rerun dbt. `-DryRun` prints the commands without loading data or building models. For a scheduled run, the SQL Server service account must be able to read the CSV directory.

The stages can still be run separately when diagnosing a failure:

```sql
EXEC bronze.load_bronze_tables;
```

```powershell
.\.venv\Scripts\dbt.exe build --project-dir . --profiles-dir profiles
```

`dbt build` rebuilds the configured table models and the sales history view, then runs their data tests. The project currently uses full table rebuilds so that source corrections and late-arriving rows are reflected consistently; the source feeds do not yet provide a single reliable incremental watermark.

Useful focused commands:

```powershell
.\.venv\Scripts\dbt.exe build --select +fact_sales --project-dir . --profiles-dir profiles
.\.venv\Scripts\dbt.exe test --project-dir . --profiles-dir profiles
.\.venv\Scripts\dbt.exe docs generate --project-dir . --profiles-dir profiles
```

The gold outputs, including `fact_sales`, are in `Blue_canopy.dbt_dev_gold`. Silver outputs are in `Blue_canopy.dbt_dev_silver`. The previous pilot relations in `dbt_dev` are retained as-is.

## Modeling notes

- The bronze product and HR sources already contain effective-dated versions. They are modeled as SCD2 history rather than snapshotted a second time.
- Current SCD versions use `valid_to IS NULL`; as-of joins treat that as open-ended.
- Age and tenure change over time, so the historical employee-version dimension focuses on stable attributes. Date-dependent metrics belong in a separate as-of model.
- E-commerce order metadata is unpacked with `STRING_SPLIT`'s ordinal output. This avoids assigning comma-separated fields an arbitrary order.
- Validate the current business rules and compare results with the legacy tables before switching downstream consumers from `gold` to `dbt_dev_gold`.
