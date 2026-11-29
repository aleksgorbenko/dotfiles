---
paths:
  - "**/*.swift"
  - "**/Package.swift"
  - "**/*.md"
---
# Apple App Data and Sync Patterns

> Propose a storage, sync, background or multi-process design only from this file; anything else needs a cited source first.
> Load the `sqlite` skill for SQLite schema, blob, trigger and transaction details.

## Choose the store

| Data | Store | Source |
|---|---|---|
| Preferences, flags, under 1 MB and 1024 keys, nothing sensitive | `NSUbiquitousKeyValueStore` | [KVS], [Decide] |
| Secrets | Keychain; access group to share | [KVS], [Keychain] |
| Files the user creates | iCloud Documents (ubiquity container) with `NSFileCoordinator` | [Decide], [Coord] |
| Model graph, default sync timing | SwiftData / `NSPersistentCloudKitContainer` | [Decide], [Mirror] |
| Own local store (SQLite) | `CKSyncEngine` | [Engine], [WWDC23] |
| Public data | CloudKit public database operations, never `CKSyncEngine` | [Engine] |

## App data architecture

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Local Source of Truth | UI waits on network; offline breaks | All user data | UI reads only the local store; sync writes into it | [Offline], [Remote], [Local] |
| Reactive Reads | Screens show stale copies | Every list and detail view | Observe the store (`@Query`, observation); never hold a second copy | [Offline], [Arch] |
| Repository | Callers know where data lives | Every data type | One store type per data type in front of local and remote sources | [DataLayer] |
| Model per Boundary | Remote types leak into the app | Every sync boundary | Map `CKRecord` to the model; keep only its encoded system fields on the model | [Remote], [Offline] |
| Deferred Launch Work | Slow first frame | Every launch | Show stored content first; sync asynchronously; open storage on first use | [Launch] |

## Writes

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Lazy Write | Edits lost offline or on crash | Data that matters to the user | Write locally, then queue the change; `state.add(pendingRecordZoneChanges:)` | [Offline], [Engine] |
| Queued Write | Fire-and-forget sends | Analytics, logs | Persistent queue drained when online | [Offline] |
| Online-only Write | Change valid only if the server accepts it | Payments, transfers | Await the server, then write locally | [Offline] |

## Sync

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Push as Hint, Fetch as Truth | Polling drains battery; pushes coalesce or drop | Remote changes | `CKDatabaseSubscription` silent push, then fetch all changes since the token | [Remote], [Push], [Engine] |
| Incremental Fetch | Full refetch wastes data | Every fetch | `CKServerChangeToken`; first fetch with `nil` | [Remote], [Share] |
| Persisted Sync State | Engine restarts from scratch | Every `CKSyncEngine` | Save `stateSerialization` on each `.stateUpdate`; pass it back at launch | [Engine], [WWDC23] |
| System-scheduled Sync | App-driven timers fight the system | Default | Engine schedules on good conditions; `fetchChanges` / `sendChanges` only for pull-to-refresh, "back up now", tests | [Engine], [WWDC23], [CDSync] |
| Optimistic Concurrency | Concurrent saves overwrite | Every record save | `recordChangeTag`; on `serverRecordChanged` merge into the server record and save that | [Conflict], [Tag] |
| Last Write Wins | Two offline devices edit one item | Most mobile data | Compare edit times; per field when records have independent fields | [Offline], [SQLiteData] |
| CRDT | Concurrent edits inside one text or list | Collaborative documents | CRDT document (Automerge) | [Local] |
| Tombstone Identity | Deleted item cannot be matched elsewhere | Every delete that syncs or crosses processes | Stable ID kept after delete: `preserveValueOnDeletion`, Preserve After Deletion | [SDHistory], [CDHistory] |
| Engine per Database | One scope blocks another | Private and shared data | One `CKSyncEngine` per database | [Engine], [WWDC23] |
| Zone or Hierarchy Share | Sharing the wrong records | Sharing with other people | Share a custom zone (unbounded set) or a root record hierarchy (`CKShare`) | [Shared] |

## App, extensions and widgets

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Shared Container | Extension cannot reach app data | Widgets, extensions, helper apps | App group container; `UserDefaults(suiteName:)` for small values | [Groups] |
| Change History | Process misses another process's writes | App plus extensions, batch imports | Persistent history / SwiftData history; author per writer; token saved to disk; purge after all readers consume | [CDHistory], [SDHistory], [WWDC24] |
| Stable Snapshot | Remote merge deletes rows a screen shows | Views over a syncing store | Core Data query generations | [Generations], [CDSync] |
| Coordinated File Access | Two processes corrupt one file | Files shared across processes or iCloud | `NSFileCoordinator` per operation, `NSFilePresenter` | [Coord] |
| Shared Keychain | Secret needed by several apps | App suites | Keychain access group | [Keychain] |

## Large data and performance

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| External Asset | Large values bloat records | Any field over a few KB, photos, files | `CKAsset`; name in its own field; move out of staging at once; orphan, never delete | [Asset] |
| Selective Fetch | Downloads bytes the screen ignores | Lists over records with assets | `desiredKeys` without the asset field | [Asset] |
| Purgeable Derived Data | Rebuildable files bloat backups | Thumbnails, caches | `Library/Caches`; re-downloadable files `isExcludedFromBackup` | [Backup] |
| Prefetch and Cancel | Cells wait on loads | Scrolling collections | Prefetching data source; cancel when no longer needed | [Prefetch] |

## Background work

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Finish on Background | Save cut off when the app leaves | Finishing a save or send | `beginBackgroundTask`, end it before expiry | [BGChoose] |
| Deferred Maintenance | Heavy work hurts battery | Database maintenance, reindexing | `BGProcessingTask`; macOS `NSBackgroundActivityScheduler` | [BGChoose], [Activity] |
| Periodic Refresh | Content stale at open | Regular content refresh | `BGAppRefreshTask` | [BGChoose] |
| Background Push | Server change at irregular times | Infrequent remote changes | `content-available` push, at most two or three per hour, not guaranteed | [BGChoose], [Push] |

## Resilience

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Engine-owned Retry | Hand-rolled retry loops | Network, rate limit, zone busy, account errors | Leave them to `CKSyncEngine`; it honours retry-after | [Engine], [WWDC23] |
| Exponential Backoff | Retry storms | Own network calls | Growing intervals, capped retries | [Offline] |
| Account Change Reset | One account's data reaches another | Sign out, account switch | Handle `.accountChange`: delete local synced data and state | [Engine], [WWDC23] |
| Rebuild from Local Copy | Server copy lost | `zoneNotFound` with `CKErrorUserDidResetEncryptedDataKey` | Delete and recreate zones; re-upload local data | [Encrypt] |
| Confirm Before Purge | User-deleted zone wipes the device | `userDeletedZone` | Ask the user before deleting local data | [Encrypt] |

## Privacy and schema

| Pattern | Problem | Use when | Apple implementation | Source |
|---|---|---|---|---|
| Encrypted Fields | Server reads user content | All user content fields | `encryptedValues`; assets encrypted already; no indexes on them; decide before the field ships | [Encrypt] |
| File Protection | Device files readable when locked | iOS user files | Complete protection for user files; weaker only for background access | [FileProt] |
| Additive Schema | Old app versions break | Every CloudKit schema change | Add types and fields only; promote to production before release | [Design], [SDSync], [Encrypt] |
| Sync-compatible Model | Model cannot sync | SwiftData / Core Data with CloudKit | No unique constraints, no required relationships | [SDSync], [Mirror] |

## Sources

- [Arch] https://developer.android.com/topic/architecture
- [DataLayer] https://developer.android.com/topic/architecture/data-layer
- [Offline] https://developer.android.com/topic/architecture/data-layer/offline-first
- [Local] https://www.inkandswitch.com/essay/local-first/
- [SQLiteData] https://swiftpackageindex.com/pointfreeco/sqlite-data/main/documentation/sqlitedata/cloudkitsync
- [WWDC23] https://developer.apple.com/videos/play/wwdc2023/10188/
- [WWDC24] https://developer.apple.com/videos/play/wwdc2024/10075/
- [Engine] https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5
- [Remote] https://developer.apple.com/documentation/cloudkit/remote-records
- [Share] https://developer.apple.com/documentation/cloudkit/sharing-cloudkit-data-with-other-icloud-users
- [Shared] https://developer.apple.com/documentation/cloudkit/shared-records
- [Conflict] https://developer.apple.com/documentation/cloudkit/ckerror/code/serverrecordchanged
- [Tag] https://developer.apple.com/documentation/cloudkit/ckrecord/recordchangetag
- [Asset] https://developer.apple.com/documentation/cloudkit/ckasset
- [Encrypt] https://developer.apple.com/documentation/cloudkit/encrypting-user-data
- [Design] https://developer.apple.com/documentation/cloudkit/designing-and-creating-a-cloudkit-database
- [Decide] https://developer.apple.com/documentation/cloudkit/deciding-whether-cloudkit-is-right-for-your-app
- [Mirror] https://developer.apple.com/documentation/coredata/mirroring-a-core-data-store-with-cloudkit
- [CDSync] https://developer.apple.com/documentation/coredata/syncing-a-core-data-store-with-cloudkit
- [CDHistory] https://developer.apple.com/documentation/coredata/consuming-relevant-store-changes
- [Generations] https://developer.apple.com/documentation/coredata/accessing-data-when-the-store-changes
- [SDSync] https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices
- [SDHistory] https://developer.apple.com/documentation/swiftdata/fetching-and-filtering-time-based-model-changes
- [KVS] https://developer.apple.com/documentation/foundation/nsubiquitouskeyvaluestore
- [Keychain] https://developer.apple.com/documentation/security/sharing-access-to-keychain-items-among-a-collection-of-apps
- [Groups] https://developer.apple.com/documentation/xcode/configuring-app-groups
- [Coord] https://developer.apple.com/documentation/foundation/nsfilecoordinator
- [Backup] https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup
- [Prefetch] https://developer.apple.com/documentation/uikit/uicollectionviewdatasourceprefetching
- [Launch] https://developer.apple.com/documentation/xcode/reducing-your-app-s-launch-time
- [BGChoose] https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app
- [Activity] https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler
- [Push] https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app
- [FileProt] https://developer.apple.com/documentation/uikit/encrypting-your-app-s-files
