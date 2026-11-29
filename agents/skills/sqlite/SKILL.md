---
name: sqlite
description: >
  SQLite schema, binary data, transactions, triggers, change tracking and sync-ready tables for app
  databases (GRDB, SQLiteData, sqlite3). Use when designing tables, "where do I store images/files",
  "store blobs", writing migrations, a transactional outbox, triggers, FTS search, WAL settings, or
  wiring a SQLite store to CKSyncEngine. Not for choosing a sync architecture (rules/swift/swift-cloud-patterns.md).
---

# SQLite

## Binary data

- Store a value over 100 KB as a file in Application Support; the row keeps file name, byte size and hash.
- Keep a value under 100 KB in a `BLOB` column of its own table keyed by the parent ID.
- Never put bytes inside a JSON or `TEXT` column; never base64.
- Read a large `BLOB` with incremental I/O (`sqlite3_blob_open`); never select it in list queries.

## Schema

- Use a `TEXT` UUID primary key for synced tables; never an integer row ID.
- Never put a `UNIQUE` constraint on a synced table; deduplicate in the merge.
- Add columns as nullable or with a default; older app versions write rows without them.
- Run migrations in order with a registered migrator (GRDB `DatabaseMigrator`); never edit a shipped migration.
- Turn on `PRAGMA foreign_keys = ON` per connection.
- Use `STRICT` tables.

## Connections

- Use WAL mode: one writer, many readers (GRDB `DatabasePool`).
- Keep every transaction short; never hold one across a network call or `await` on another service.
- Use `BEGIN IMMEDIATE` for write transactions.

## Change tracking

- SQLite has no change feed; only in-process hooks (GRDB `TransactionObserver`, `ValueObservation`, `DatabaseRegionObservation`).
- Write each changed row and its outbox row in one transaction, through `AFTER INSERT/UPDATE/DELETE` triggers or the same write.
- Make the outbox `id INTEGER PRIMARY KEY AUTOINCREMENT`, the row key, the change kind and the queue time.
- Skip outbox writes for rows applied from the server: the trigger `WHEN` checks an app-registered SQL function.
- Use observation only to wake the sender; the outbox table is the truth.

## Outbox with CKSyncEngine

- At launch and after each commit, hand outbox rows to `state.add(pendingRecordZoneChanges:)`.
- On `.sentRecordZoneChanges`, in one transaction: save each record's system fields (`encodeSystemFields`), delete outbox rows up to the highest sent ID, save `stateSerialization`.
- On `.fetchedRecordZoneChanges`, in one transaction: merge, apply deletes, save `stateSerialization`.
- Keep a `sync_record` table of system fields per row; build each upload from it.
- Keep per-field modification times per row for the merge.

## Search and views

- Use an FTS5 external-content table kept current by triggers; rebuild it, never sync it.
