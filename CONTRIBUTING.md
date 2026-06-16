# Contributing

This repository is maintained as a small reference implementation for BigQuery scheduled query backup and cleanup workflows.

Contributions are welcome when they strengthen one or more of these qualities:

- operational usefulness
- implementation clarity
- reuse as a reference pattern
- accuracy of documented behavior

## Contribution Principles

- keep the repository focused on the current problem space
- prefer practical improvements over broad abstractions
- do not market capabilities the code does not implement
- preserve a lightweight adoption path
- document behavioral changes in the README when they affect scope, outputs, or operating assumptions

## Good Fit Changes

- robustness improvements in the Bash implementation
- clearer output contracts or safety notes
- better handling of BigQuery scheduled query metadata
- improvements to portability across Bash-compatible environments
- extensions that remain directly relevant to backup, export, audit, or controlled cleanup workflows

## Changes That Need Extra Care

Please avoid reframing the project as:

- a tutorial repository
- a sandbox or study project
- a complete BigQuery administration platform
- a restore framework, unless that capability is actually added and documented end to end

If you propose a broader feature, keep the implementation grounded in the current repository purpose and describe the operational value clearly.

## Documentation Standard

README and contribution updates should:

- stay in English
- use direct, technical language
- emphasize practical adoption and extensibility
- keep claims aligned with the current implementation

## Pull Requests

When opening a pull request, include:

- what operational problem the change improves
- whether the output structure or usage contract changes
- any new assumptions, dependencies, or risks introduced
