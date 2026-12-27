# Serverpod Offline Files

A Serverpod module that synchronizes files next to the rows of
`serverpod_offline_sync`. [README.md](README.md) has the commands and lists the docs.

## Rules

Keep the module ready to contribute to Serverpod.

* Breaking changes are fine as this is currently Alpha, but call them out.
* Follow the public APIs and package layout of `serverpod_offline_sync` at the pinned version.
  Use `client.offlineFiles` and `session.offlineFiles` as entry points.
* Keep both packages independent of Flutter and of any application. The app supplies its own reference
  lookup, retention policy and scheduling. Use Serverpod's storage, authentication and sync spaces.
* Scope metadata and transfers to the same space. Check membership and write access on the server.
  Keep file bytes out of row sync and preserve pending copies across restarts.
* Add a focused test with every behavior change. Integration tests go in `tests/serverpod_offline_files/`.
* After a change to a model or an endpoint, run the bootstrap and commit the generated code in `packages/`.
  Git ignores that of the test project and the demo.
* After a change to a table, also run `serverpod create-migration` in the module first, then in the test
  project and the demo in `examples/offline_files/`, and commit the migrations. Call it out: consuming
  servers need a migration of their own.
* A change to a table with `database: sync` locks out every app that is not updated. Collect them.
* A change that makes a doc wrong fixes the doc in the same change. The skills in `packages/*/skills/` are docs too.
  Their directory names must start with the package name, or the `skills` CLI skips them. They are installed without
  this repository, so link to nothing outside the skill.
