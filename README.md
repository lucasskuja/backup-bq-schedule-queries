# BigQuery Scheduled Query Backup Reference

This repository provides a reference Bash implementation for exporting BigQuery scheduled queries and their transfer metadata into a filesystem snapshot that can be reviewed, versioned, or used in controlled cleanup workflows.

The current implementation is intentionally small and shell-based. It is designed to be easy to adopt as-is, extend inside internal platform tooling, or use as a starting point for more opinionated operational automation around BigQuery scheduled queries.

## What This Repository Is

This project captures a reusable operational pattern for BigQuery scheduled query management:

- discover scheduled queries across one or more transfer locations
- filter transfer configs by status
- export SQL and metadata artifacts to a predictable directory structure
- keep an execution log for auditability
- optionally delete transfer configs after backup

It is best understood as a reference implementation for backup and cleanup workflows, not as a full lifecycle management framework.

## Current Scope

The script currently supports:

- BigQuery Data Transfer Service scheduled queries (`dataSourceId == "scheduled_query"`)
- status-based filtering: `ativas`, `pausadas`, or `todas`
- multi-location scanning through `BQ_LOCATIONS`
- SQL extraction into `query.sql`
- lightweight and full metadata capture through `metadado-ls.json` and `metadado-show.json`
- minimal mode for SQL-only export
- optional deletion after backup

The repository does not currently implement restore, recreation, scheduling orchestration, or CI/CD packaging.

## Repository Structure

```text
.
|-- backup-bigquery-scheduled-queries.sh
|-- README.md
`-- sample-output/
```

- `backup-bigquery-scheduled-queries.sh`: reference implementation
- `sample-output/`: sample generated output from a previous execution

## When To Use This Pattern

This repository is useful when you need a practical baseline for:

- backing up paused or active scheduled queries before cleanup
- exporting scheduled query SQL for review or migration
- capturing transfer configuration metadata for audit trails
- building a lightweight operational utility without introducing a larger framework

## How It Works

For each configured location, the script:

1. Lists transfer configs with `bq ls --transfer_config`.
2. Filters only `scheduled_query` configs with `jq`.
3. Applies the selected status filter.
4. Writes `query.sql` from `params.query`.
5. Stores listing metadata and detailed transfer metadata when `MINIMAL` is not enabled.
6. Appends execution details to a timestamped log file.
7. Optionally deletes the processed transfer config after backup.

## Prerequisites

- Google Cloud SDK with `bq` available in `PATH`
- `jq`
- Bash
- BigQuery Data Transfer API enabled on the target project
- permissions to list, inspect, and optionally delete transfer configs

Quick validation:

```bash
bq version
jq --version
gcloud services enable bigquerydatatransfer.googleapis.com --project=<PROJECT_ID>
```

## Usage

Make the script executable:

```bash
chmod +x backup-bigquery-scheduled-queries.sh
```

Run the backup using the default filter for paused scheduled queries:

```bash
./backup-bigquery-scheduled-queries.sh <PROJECT_ID>
```

Delete transfer configs after backup:

```bash
./backup-bigquery-scheduled-queries.sh <PROJECT_ID> deletar=true
```

Filter by status:

```bash
./backup-bigquery-scheduled-queries.sh <PROJECT_ID> status=ativas
./backup-bigquery-scheduled-queries.sh <PROJECT_ID> status=pausadas
./backup-bigquery-scheduled-queries.sh <PROJECT_ID> status=todas
```

Combine options in any order:

```bash
./backup-bigquery-scheduled-queries.sh <PROJECT_ID> deletar=true status=ativas
```

Override transfer locations:

```bash
BQ_LOCATIONS="us eu southamerica-east1" ./backup-bigquery-scheduled-queries.sh <PROJECT_ID>
```

Enable SQL-only export:

```bash
MINIMAL=true ./backup-bigquery-scheduled-queries.sh <PROJECT_ID>
```

## Output Contract

Each execution generates:

- `logs/log-<timestamp>.txt`: execution log with processed items and totals
- `<PROJECT_ID>/<timestamp>/<DISPLAY_NAME>__<CONFIG_ID>/query.sql`
- `<PROJECT_ID>/<timestamp>/<DISPLAY_NAME>__<CONFIG_ID>/metadado-ls.json`
- `<PROJECT_ID>/<timestamp>/<DISPLAY_NAME>__<CONFIG_ID>/metadado-show.json`

Example:

```text
./logs/log-2025-10-02_16-10-47.txt
./my-project/
  `-- 2025-10-02_16-10-47/
      `-- example-scheduled-query__638944b9-0000-2a32-a1a9-f403045f3116/
          |-- query.sql
          |-- metadado-ls.json
          `-- metadado-show.json
```

When `MINIMAL=true`, only `query.sql` is written for each scheduled query.

## Safety Notes

- Deletion is opt-in and only happens when `deletar=true` is explicitly provided.
- The script assumes the operator has already authenticated `bq` against the correct GCP context.
- Transfer config discovery depends on the configured locations. If a location is omitted, matching scheduled queries in that region will not be exported.

## Extensibility

This repository is intentionally simple, but it is structured around reusable behaviors that can be extended into:

- wrapper scripts for environment-specific operations
- scheduled administrative jobs
- internal platform utilities
- migration or decommissioning workflows
- higher-level tooling that standardizes export and retention policies

## Known Limitations

- current parameter names are CLI-friendly but still localized (`deletar`, `ativas`, `pausadas`, `todas`)
- no restore or recreation workflow is included
- no test suite is included in the current repository
- no packaging, release automation, or containerization is included
- metadata filenames remain localized to preserve compatibility with the current implementation

## Example Output

The `sample-output/` directory contains a real sample output tree produced by the script so the repository can show the generated artifact structure without introducing synthetic claims.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines aligned with the repository's reference-project positioning.

## References

- BigQuery scheduled queries
- BigQuery Data Transfer Service transfer configurations
- `bq` CLI reference
- `jq` manual
