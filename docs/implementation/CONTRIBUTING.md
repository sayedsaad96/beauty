# Contributing

Pick a ready task from [implementation progress](progress.md) and follow the [implementation plan](README.md). Keep each task in its own commit and, when a remote is available, its own pull request. Name branches `task/<task-id>-<slug>` and commits `<task-id>: <title>`.

Record the task status and verification results in `progress.md`. Run the task's acceptance checks before committing. Once the CI scripts are available, run `tool/ci/verify.sh` or `tool/ci/verify.ps1` for general changes and the corresponding backend script for database changes.

Keep credentials and local environment values out of Git. Commit placeholder-only example files for developers to copy. Add a new migration to change an applied database schema. Never edit an applied migration.

The exported Figma Make source under `docs/design/figma-make-source/` is a design reference. The build does not use it.
