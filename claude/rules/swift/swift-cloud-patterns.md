---
paths:
  - "**/*.swift"
  - "**/Package.swift"
  - "**/*.md"
---
# Swift Cloud and Storage Patterns

> Propose only patterns from this file for local storage and iCloud sync; anything else needs a cited Apple or SQLite source first.

## Choose the store

| Data | Use |
|---|---|
| Preferences, feature flags, under 1 MB and 1024 keys | `NSUbiquitousKeyValueStore`; never secrets (unencrypted) |
| Secrets | Keychain (data protection, synchronizable when shared) |
| User documents the user sees as files | iCloud Documents with `NSFileCoordinator` / `NSFilePresenter` |
| Records, Core Data or SwiftData, default sync timing is fine | `NSPersistentCloudKitContainer` / SwiftData `cloudKitDatabase` |
| Records in your own SQLite (GRDB) with your own schema | `CKSyncEngine`, private (and shared) database only |
| Public data for all users | `CKDatabase` operations; never `CKSyncEngine` |

## Binary data

- Store a binary value over 100 KB as a file in Application Support; the row keeps only its file name, byte size and hash.
- Keep binary values under 100 KB in a `BLOB` column of their own table keyed by the parent ID; never inside a JSON or `TEXT` column.
- Never base64-encode bytes into a database column or a record field.
- Sync any value over a few kilobytes as a `CKAsset`; store the file name in its own field, since CloudKit keeps only the bytes.
- Move a fetched `CKAsset` file out of its staging folder into the app's folder at once; the system clears staging.
- Remove an asset by setting its field to nil and saving; never delete it from the server directly.
- Fetch records with `desiredKeys` that skip assets the screen does not need.

## Local change tracking

- Write each changed row and its pending-sync entry in one SQLite transaction (transactional outbox); never queue the sync in memory after the commit.
- Record pending changes with SQLite triggers or in the same write transaction; SQLite has no change feed beyond in-process hooks (GRDB `TransactionObserver`, `DatabaseRegionObservation`).
- Use observation only to wake the sync engine; the outbox table is the source of truth.
- Skip outbox writes for rows applied from the server (a flag the triggers check, like SQLiteData's `SyncEngine.isSynchronizing`).

## CKSyncEngine

- Create the engine at launch with the last saved `stateSerialization`, whatever the account state.
- Save `stateSerialization` on every `.stateUpdate` in the same transaction as the fetched or sent changes it belongs to.
- Hand outbox entries to `state.add(pendingRecordZoneChanges:)` at launch and after each commit; the engine de-duplicates and schedules.
- Build batches with `RecordZoneChangeBatch(pendingChanges:recordProvider:)`, only within `context.options.scope`; drop pending IDs whose row no longer exists.
- On `.sentRecordZoneChanges`, in one transaction: save each saved record's system fields, delete the matching outbox entries, save the state.
- Delete only outbox entries queued at or before the batch; a newer entry for the same row stays for the next send.
- Keep each row's last server record (`encodeSystemFields`) and build the next upload from it; never send a fresh `CKRecord` for a known row.
- Trust the scheduler (`automaticallySync` on); call `fetchChanges` / `sendChanges` only for an explicit user action or a test.
- Use one engine per database (private, shared), each with its own saved state.
- Use one custom zone per data set in the private database.
- Use a globally unique `TEXT` UUID primary key as the record name: ASCII, under 255 characters, no leading underscore; never an integer row ID.

## Conflicts and errors

- On `serverRecordChanged`, merge local changes into the server record from the error and save that; never retry the client or ancestor copy.
- Merge field by field with a per-field modification time (last edit wins per field); never whole-record overwrite.
- Deduplicate by content in the merge step; never rely on a `UNIQUE` constraint in a synced table.
- On `zoneNotFound`, queue a zone save and re-queue the record; with `CKErrorUserDidResetEncryptedDataKey`, recreate the zone and re-upload everything.
- On `unknownItem`, clear the stored system fields and re-upload, or delete locally when the user deleted it elsewhere.
- On `userDeletedZone`, ask the user before deleting local data.
- On `quotaExceeded`, stop sending and tell the user; keep the outbox.
- Leave network, rate-limit, zone-busy and account-unavailable errors to the engine; it retries and honours retry-after.
- Split a batch that fails with `limitExceeded`; keep batches at or under 250 records.

## Accounts

- `.signIn`: keep local data and queue every row and the zone for upload.
- `.signOut` and `.switchAccounts`: delete synced local data and the saved state; never upload one account's data to another.

## Privacy

- Put every user-content field in `encryptedValues`; assets are encrypted already, references are not.
- Never query or sort on an encrypted field; filter locally.
- Decide encryption before a field first ships; an existing plain field cannot become encrypted.

## Schema

- Treat the production CloudKit schema as additive: add record types and fields, never remove or rename.
- Add local columns as nullable or with a default; older app versions write records without them.
- Promote the development schema to production before shipping code that writes a new field.

## Testing

- Test sync with two engines on two local stores, `automaticallySync` off, calling `sendChanges` / `fetchChanges` explicitly.
- Test push delivery on a real Mac; the Simulator does not receive remote notifications.
