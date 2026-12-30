-- Safe baseline migration entrypoint for legacy v0.1.0 (`SCHEMA_VERSION = 1`) saves.
-- Runs automatically once on any save created prior to the Megastructures baseline harness,
-- upgrading `storage.er` idempotently to `SCHEMA_VERSION = 2` and recording `migration_history`.

local er_storage = require("scripts.util.storage")
er_storage.migrate({ source = "0.1.0_baseline_guard" })
