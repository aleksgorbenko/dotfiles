---
paths:
  - "**/*.swift"
  - "**/Package.swift"
  - "**/*.md"
---
# Swift Cloud Design Patterns

> Propose a storage or sync design only from the patterns in this file; anything else needs a cited Apple or industry source first.
> Load the `sqlite` skill for SQLite schema, blob, trigger and transaction details.

## Choose the store

| Data | Store |
|---|---|
| Preferences under 1 MB and 1024 keys | `NSUbiquitousKeyValueStore` |
| Secrets | Keychain, synchronizable when shared across devices |
| Documents the user sees as files | iCloud Documents with `NSFileCoordinator` |
| Records, default sync timing is fine | SwiftData `cloudKitDatabase` / `NSPersistentCloudKitContainer` |
| Records in an own SQLite schema | SQLite plus `CKSyncEngine` |
| Public data for every user | CloudKit public database operations |

## Data management

| Pattern | Problem | Use when | Apple building block |
|---|---|---|---|
| Single Source of Truth (local-first) | UI waits on the network, offline breaks | Always, for user data | Local store is truth; UI observes it; sync runs behind it |
| Claim Check | Large bytes overload records and rows | Any payload over a few KB | File on disk plus reference row; `CKAsset` in the record |
| Materialised View | Queries need a shape the source lacks | Search, thumbnails, counts | Local derived index rebuilt from the source; never synced |
| Partitioning | One failure or share scope covers everything | Data sets with separate lifecycles or sharing | One CloudKit custom zone per data set; `CKShare` per zone |
| Change Log (CDC) | Other processes miss writes | App extensions, widgets, sync | Core Data persistent history, SwiftData history, SQLite outbox table |
| Parallel Change (expand-contract) | Old app versions break on schema change | Every schema change | Additive CloudKit schema; new fields optional; never rename or remove |
| External Configuration Store | Settings shipped in the binary | Cross-device preferences | `NSUbiquitousKeyValueStore` |

## Sync and messaging

| Pattern | Problem | Use when | Apple building block |
|---|---|---|---|
| Transactional Outbox | Crash between local write and send loses the change | Every synced write | Outbox row in the same transaction; delete after confirmed send |
| Delta Sync (change token) | Full refetch wastes time and battery | Every fetch | `CKServerChangeToken`, `CKSyncEngine` state, history token |
| Push-to-Pull | Polling drains battery and lags | Remote changes | `CKDatabaseSubscription` silent push as a hint; then fetch changes |
| Idempotent Consumer | Retries and replays apply twice | Every receive and resend | Upsert by stable record name; same input, same result |
| Optimistic Concurrency | Concurrent writers overwrite each other | Every record save | `recordChangeTag`; `serverRecordChanged` returns the server copy |
| Per-field Last Writer Wins | Whole-record overwrite drops edits | Records edited on several devices | Per-field modification time merged into the server record |
| CRDT | Concurrent edits inside one text or list | Collaborative text | Automerge or Yjs document stored as a `CKAsset` |
| Tombstone | Deletes reappear from other devices | Every delete | Delete sent through the outbox; `CKSyncEngine` deletion |
| Queue-Based Load Levelling | Bursts of writes flood the server | Bulk import, first sync | `CKSyncEngine` scheduler and batches |
| Anti-Corruption Layer | `CKRecord` leaks into domain code | Every sync boundary | One mapper between `CKRecord` and the domain value |

## Reliability

| Pattern | Problem | Use when | Apple building block |
|---|---|---|---|
| Retry with Backoff | Transient network and server errors | Network, rate limit, zone busy | `CKSyncEngine` retries; else honour `CKError.retryAfterSeconds` |
| Circuit Breaker | Repeating a call that cannot succeed | `quotaExceeded`, account unavailable | Stop sending, keep the outbox, resume on account or user action |
| Bulkhead | Sync failure blocks the app | Always | Local writes never wait on sync; one engine per database |
| Throttling | Server rejects bursts | All CloudKit traffic | Engine scheduling; `requestRateLimited` honoured |
| Health Monitoring | User cannot tell sync is stuck | Any synced app | `CKContainer.accountStatus`, `.CKAccountChanged`, visible sync state |
| Compensating Action | Account change leaves wrong data | Sign out, account switch, zone deleted | Delete local synced data and state; ask before deleting on `userDeletedZone` |
| Scheduler Agent Supervisor | Work dies with the app | Long sync or cleanup | `BGTaskScheduler`, `NSBackgroundActivityScheduler` |

## Security

| Pattern | Problem | Use when | Apple building block |
|---|---|---|---|
| Federated Identity | Own accounts and passwords | Any per-user cloud data | iCloud account; Sign in with Apple |
| Valet Key | Sharing needs scoped access | Sharing with other users | `CKShare` with participant permissions |
| Quarantine | Bad remote data corrupts the store | Every receive | Validate type, size and schema version before merge |
| Client-side Encryption | Server sees user content | Every user-content field | `encryptedValues`; Keychain; data protection classes |

## Antipatterns

- Bytes inline in a synced record or database row instead of Claim Check.
- In-memory sync queue instead of Transactional Outbox.
- Polling the server instead of Push-to-Pull.
- Whole-record overwrite instead of Per-field Last Writer Wins.
- Fresh `CKRecord` for a known row instead of Optimistic Concurrency.
- `UNIQUE` constraint or integer ID in a synced table instead of a UUID record name.
- Own auth server instead of Federated Identity.
